#!/bin/sh
# Standalone multi-process loopback harness. The only data is the synthetic
# 12-step test vector. The server processes are bounded by the enclosing gate.
set -eu
case "$1" in /*) bin=$1 ;; *) bin="$PWD/$1" ;; esac
inspect=$(dirname "$bin")/capture
test -x "$inspect" || { echo 'Build the capture checker beside the app first.' >&2; exit 3; }
run() { timeout -k 4 45 ${OI_EMULATOR:+"$OI_EMULATOR"} "$bin" "$@"; }
spawn() {
  label=$1; shift
  timeout -k 4 54 ${OI_EMULATOR:+"$OI_EMULATOR"} "$bin" "$@" >"$label.bin" 2>"$label.log" &
  pid=$!
}
ready() {
  for _ in $(seq 1 800); do
    grep -qs "$2" "$1.log" && return 0
    sleep 0.02
  done
  echo "timeout waiting for $1 $2" >&2
  exit 1
}
refuse() {
  expected=$1; shift
  rc=0; run "$@" >negative.bin 2>negative.log || rc=$?
  test "$rc" = "$expected" || exit 1
}
umask 077
work=$(mktemp -d "${TMPDIR:-/tmp}/oi-net.XXXXXXXX")
trap 'status=$?; if [ "$status" != 0 ]; then for f in ./*.log; do [ ! -e "$f" ] || { echo "$f" >&2; tail -10 "$f" >&2; }; done; fi; rm -rf "$work"; exit "$status"' EXIT
cd "$work"
base=127.0.0.1:${OI_TEST_PORT_PREFIX:-3193}
client=${base}1
worker=${base}2
backup=${base}3
broker=${base}4
run create owner >owner
owner=$(run key owner)
node=$(run identity node)
spare=$(run identity spare)
bkey=$(run identity broker)
reader=$(run identity reader)
run enroll owner "$node" 2 "$spare" 2 "$reader" 0 >roster
for p in node spare reader; do
  run invite owner "$(run key "$p")" >invite
  run join "$p" <invite >joined
  run always-ready "$p"
done
refuse 65 worker reader "$owner" "$worker"
refuse 65 tunnel owner "$reader" "$worker" 1 3
refuse 65 worker node "$bkey" "$worker"
refuse 64 worker node "$owner" 0.0.0.0:8850
run logits builtin 12 3 --reference >reference
for mode in mesh tunnel auto; do
  spawn serving worker node "$owner" "$worker" "$client"
  wp=$pid
  ready serving 'worker ready'
  if [ "$mode" = mesh ]; then
    run discover owner "$node" "$worker" --bind "$client" >discover 2>probe.log
    grep -q 'discovery ms=' probe.log
  fi
  run "$mode" owner "$node" "$worker" 12 3 --bind "$client" >"$mode.bin" 2>"$mode.log"
  wait "$wp"
  cmp reference "$mode.bin"
  grep -q 'first logits ns=' "$mode.log"
  if [ "$mode" = auto ]; then
    grep -q 'auto selected' auto.log
    grep -q 'encrypted open ns=' auto.log
  else
    grep -q 'completed positions=12' serving.log
  fi
done
echo 'LAN PASS discovery, encrypted direct, measured placement, exact 384 logits'
for mode in relay direct; do
  set -- --capture
  if [ "$mode" = relay ]; then set -- --capture --relay-only; fi
  spawn broker broker broker "$owner" "$node" "$broker" "$@"
  bp=$pid
  ready broker 'broker ready'
  spawn serving worker node "$owner" "$worker" --via "$bkey" "$broker"
  wp=$pid
  ready serving 'ready'
  run wan owner "$node" "$broker" 12 3 --via "$bkey" "$client" >wan.bin 2>wan.log
  wait "$wp"
  wait "$bp"
  grep -q "rendezvous $mode" wan.log
  cmp reference wan.bin
  if [ "$mode" = relay ]; then
    timeout -k 4 30 ${OI_EMULATOR:+"$OI_EMULATOR"} "$inspect" <broker.bin
    rc=0
    timeout -k 4 30 ${OI_EMULATOR:+"$OI_EMULATOR"} "$inspect" negative <broker.bin || rc=$?
    test "$rc" = 61
  else
    test ! -s broker.bin
  fi
done
echo 'OMBG01 PASS forced relay and direct rendezvous, exact reference, plaintext control refused'
# Only the process started below is signalled. Use exec so the saved pid is
# the single local stage, never a shell, a server search, or a process group.
( exec ${OI_EMULATOR:+"$OI_EMULATOR"} "$bin" worker node "$owner" "$worker" ) >primary.bin 2>primary.log &
primary=$!
spawn standby worker spare "$owner" "$backup"
second=$pid
ready primary 'worker ready'
ready standby 'worker ready'
spawn drop mesh-paced owner "$node" "$worker" 12 3 "$spare" "$backup" --bind "$client"
coordinator=$pid
ready primary '^stage=2 position=4$'
kill -0 "$primary"
kill -KILL "$primary"
killed=0
wait "$primary" 2>/dev/null || killed=$?
test "$killed" = 137
wait "$coordinator"
wait "$second"
cmp reference drop.bin
test "$(grep -c '^stage=2 position=' primary.log)" = 5
grep -q 'completed positions=12' standby.log
grep -q 'standby promoted in ms=' drop.log
grep 'standby promoted in ms=' drop.log
echo 'Failover PASS primary stopped at boundary 5, no repeated or missing positions'
# Change the signed head while a request is live. No result beyond that
# transition may be committed, and both ends must observe the new epoch.
spawn live worker node "$owner" "$worker"
wp=$pid
ready live 'worker ready'
spawn active mesh-paced owner "$node" "$worker" 12 3 --bind "$client"
cpid=$pid
ready live '^stage=2 position=1$'
run revoke owner "$node" >revocation
run export owner >epoch
run apply node <epoch >applied
cr=0; wr=0
wait "$cpid" || cr=$?
wait "$wp" || wr=$?
test "$cr" = 65
case "$wr" in 0|65) ;; *) exit 1 ;; esac
test -s active.bin && test "$(wc -c <active.bin)" -lt 1536 || exit 1
refuse 65 worker node "$owner" "$worker"
refuse 65 mesh owner "$node" "$worker" 1 3
run policy owner 38 >meter
refuse 65 mesh owner "$spare" "$backup" 1 3
echo 'Epoch PASS in-flight stream stopped and both new connections refused'

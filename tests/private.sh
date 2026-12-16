#!/bin/sh
# Black-box loopback acceptance. Only disposable profiles, fixed peers and synthetic prompts.
set -eu
case "$1" in /*) bin=$1 ;; *) bin="$PWD/$1" ;; esac
run() { timeout -k 5 78 ${OI_EMULATOR:+"$OI_EMULATOR"} "$bin" "$@"; }
expect_refusal() {
  rc=0
  run "$@" >refusal.out 2>refusal.err || rc=$?
  if [ "$rc" != 65 ]; then
    cat refusal.err >&2
    echo "expected policy refusal, got $rc" >&2
    exit 1
  fi
  test ! -s refusal.out
}
ready() {
  for _ in $(seq 1 130); do
    grep -q ready "$1" && return 0
    sleep 0.05
  done
  cat "$1" >&2
  exit 1
}
umask 077
work=$(mktemp -d "${TMPDIR:-/tmp}/oi-private.XXXXXXXX")
trap 'status=$?; if [ "$status" != 0 ]; then for log in ./*.log; do [ ! -f "$log" ] || cat "$log" >&2; done; fi; rm -rf "$work"; exit "$status"' EXIT
cd "$work"
base=127.0.0.1:${OI_PRIVATE_PORT_PREFIX:-3182}
client=${base}1
first=${base}2
second=${base}3
worker=${base}4
run create alice >created
a=$(run key alice)
b=$(run identity bob)
c=$(run identity cedar)
d=$(run identity dale)
e=$(run identity reader)
run enroll alice "$b" 2 "$c" 2 "$d" 2 "$e" 0 >members
run policy alice 52 >private
grep -q 'policy=52' private
for p in bob cedar dale; do
  run invite alice "$(run key "$p")" >ticket
  run join "$p" <ticket >joined
  run always-ready "$p"
done
for p in alice bob cedar dale; do
  run onion-card "$p" >"$p.card"
  grep -Eq '^[a-f0-9]{128}[a-f0-9]{128}$' "$p.card"
done
ca=$(cat alice.card)
cb=$(cat bob.card)
cc=$(cat cedar.card)
cdcard=$(cat dale.card)
reader=$(run onion-card reader)
expect_refusal onion alice "$b" "$client" "$first" "$cc" "$reader" "$cb" 1 3
expect_refusal tunnel alice "$b" "$worker" 1 3
expect_refusal worker bob "$a" "$worker"
expect_refusal onion alice "$b" "$client" "$first" "$cc" "$cc" "$cb" 1 3
expect_refusal onion alice "$b" "$client" "$first" "$cc" "$cdcard" "$ca" 1 3
bad=$(printf '%s' "$cb" | sed -e 's/0$/g/' -e 's/[^g]$/0/' -e 's/g$/1/')
expect_refusal onion alice "$b" "$client" "$first" "$cc" "$cdcard" "$bad" 1 3
run logits builtin 12 3 --reference >reference
run onion-hop cedar "$first" "$client" "$a" "$second" "$d" 18 2>left.log &
left=$!
run onion-hop dale "$second" "$first" "$c" "$worker" "$b" 18 2>right.log &
right=$!
run onion-worker bob "$a" "$worker" "$second" "$cdcard" "$cc" "$ca" 2>worker.log &
end=$!
ready left.log
ready right.log
ready worker.log
run onion alice "$b" "$client" "$first" "$cc" "$cdcard" "$cb" 12 3 >private.out 2>client.log
wait "$end"
grep -q 'completed positions=12' worker.log
grep -q 'OMZ1 hybrid channel ready' client.log
grep -q 'OMZ1 hybrid channel ready' worker.log
test "$(wc -c <private.out | tr -d ' ')" = 1536
cmp private.out reference
run policy alice 36 >normal
run export alice >latest
for p in cedar dale; do run apply "$p" <latest >state; done
rl=0; rr=0
wait "$left" || rl=$?
wait "$right" || rr=$?
test "$rl" = 65 && test "$rr" = 65 || exit 1
expect_refusal onion alice "$b" "$client" "$first" "$cc" "$cdcard" "$cb" 1 3
echo "OMZ1 PASS two fixed relays, 12 positions, exact logits, signed cards, policy downgrade refused, epoch closes both hops"

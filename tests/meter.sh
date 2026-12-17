#!/bin/sh
# Test driver only. All admission, accounting, comparison and interval
# calculations execute in the seeded program or the seeded guard test.
set -eu
case "$1" in /*) bin=$1 ;; *) bin="$PWD/$1" ;; esac
d=$(dirname "$bin")
group=${2:-earn}
umask 077
temp=$(mktemp -d "${TMPDIR:-/tmp}/oi-ledger.XXXXXXXX")
cd "$temp"
trap 's=$?; if test "$s" != 0; then for f in ./*.log; do test ! -e "$f" || { echo "$f" >&2; tail -5 "$f" >&2; }; done; fi; rm -rf "$temp";exit "$s"' EXIT
run() { timeout -k 3 29 ${OI_EMULATOR:+"$OI_EMULATOR"} "$bin" "$@"; }
refuse() {
  code=$1;shift;rc=0
  run "$@" >refused 2>refused.log || rc=$?
  test "$rc" = "$code" && test ! -s refused || { echo "wanted $code got $rc" >&2;exit 1; }
}
ready() {
  for ridx in $(seq 1 500);do
    grep -qs "$2" "$1" && return 0
    sleep 0.015
  done
  echo "missing $2 in $1" >&2
  exit 1
}
serve() {
  label=$1; model=$2; addr=$3; app=$4
  timeout -k 3 28 ${OI_EMULATOR:+"$OI_EMULATOR"} "$app" offer "$model" "$root" "$addr" >"$label.bin" 2>"$label.log" &
  pid=$!
  ready "$label.log" 'worker ready'
}
base=127.0.0.1:${OI_METER_PORT_PREFIX:-3254}
a=${base}1
b=${base}2
run create owner >roster
root=$(run key owner)
k=$(run identity worker)
s=$(run identity spare)
set -- "$k" 2 "$s" 2
case "$group" in
  chips) extra= ;;
  earn|race) extra=reader; set -- "$@" "$(run identity reader)" 0 ;;
  fraud) extra=wrong; set -- "$@" "$(run identity wrong)" 2 ;;
  yield) extra='mouse battery heavy thermal'
    for x in $extra; do set -- "$@" "$(run identity "$x")" 1;done ;;
  *) exit 64 ;;
esac
run enroll owner "$@" >roster
refuse 65 give owner "$k" "$a" 3
run policy owner 38 >meter
for profile in worker spare $extra;do
  run invite owner "$(run key "$profile")" >inv
  run join "$profile" <inv >joined
done
run always-ready worker
run always-ready spare
run logits builtin 12 3 --reference >mono
refuse 65 mesh owner "$k" "$a" 12 3
refuse 65 worker worker "$root" "$a"
refuse 65 offer worker "$s" "$a"
case "$group" in
chips)
  for chip in intel-xe2 intel-xe2-spv amd-rdna4 sm121;do
    timeout -k 4 32 ${OI_EMULATOR:+"$OI_EMULATOR"} "$bin" offer worker "$root" "$a" --simulate "$chip" >chip.out 2>chip.log &
    workerpid=$!
    ready chip.log 'worker ready'
    run give owner "$k" "$a" 3 --bind "$b" >sim 2>audit.log
    wait "$workerpid"; cmp mono sim
    grep -q '^peer execution mode=1$' audit.log
    echo "PASS $chip simulated worker matched all reference logits"
  done
  run credits owner "$k" |grep '^credits=4 verified=4 bad=0 '
  run verify-earning worker <owner.2.omdn |grep 'execution=1 tile=5 audited=1'
  run verify-earning worker <owner.8.omdn |grep 'execution=1 tile=6 '
  ;;
earn)
  run starter worker 3 >first
  cmp mono first
  refuse 74 starter worker 3
  run ticket reader 3 "$s" >empty
  refuse 65 spend owner "$s" "$b" <empty
  run ticket worker 3 "$s" >ticket
  refuse 65 spend owner "$s" "$b" <ticket
  test ! -e owner.1.omdn
  for i in 1 2 3;do
    serve paid worker "$a" "$bin"
    run give owner "$k" "$a" 3 >answer 2>give.log
    wait "$pid"
    cmp mono answer
    grep -q 'Independent full replay passed' give.log
  done
  run credits owner "$k" |grep '^credits=3 verified=3 bad=0 audits=3 quarantined=0 settled=3 pending=0$'
  cp ticket altered
  printf '\000\000\000\000' |dd of=altered bs=1 seek=176 conv=notrunc 2>/dev/null
  refuse 61 spend owner "$s" "$b" <altered
  refuse 65 spend owner "$k" "$a" <ticket
  refuse 65 spend owner "$s" "$b" <empty
  serve second spare "$b" "$bin"
  run spend owner "$s" "$b" <ticket >result 2>spend.log
  wait "$pid"
  cmp mono result
  refuse 74 spend owner "$s" "$b" <ticket
  run verify-earning worker <owner.2.omdn |grep 'audited=1'
  refuse 65 verify-earning spare <owner.2.omdn
  refuse 74 verify-earning worker <owner.1.omdn
  run credits owner "$k" |grep '^credits=2 verified=3 bad=0 audits=3 quarantined=0 settled=4 pending=0$'
  run credits owner "$s" |grep '^credits=1 verified=1 bad=0 audits=1 '
  test "$(cat owner.*.omdn|grep -c '^OMDN01|oi=1|event=')" = 4
  if [ -n "${OI_DROID_LEDGER:-}" ];then
    cat owner.*.omdn >log
    "$OI_DROID_LEDGER" verify log |grep '^LEDGER_SUMMARY verified=4 rejected=0$'
  fi
  run ticket worker 3 "$s" >old
  run revoke owner "$s" >revoked
  refuse 74 spend owner "$s" "$b" <old
  run credits owner "$k" |grep '^credits=2 '
  mv owner.4.omdn backup
  refuse 74 check-ledger owner
  sed 's/oi=1/oi=0/' backup >owner.4.omdn
  refuse 61 check-ledger owner
  cp backup owner.4.omdn
  cp backup owner.9.omdn
  refuse 74 check-ledger owner
  echo 'PASS starter used once, sponsor, probation, spend, repeat, revoked, torn and reordered controls' ;;
fraud)
  wrong=$(run key wrong)
  for i in 1 2 3; do
    serve false wrong "$a" "$d/guard-fixture"
    refuse 61 give owner "$wrong" "$a" 3
    wait "$pid"
    grep -q '^stage=2 position=2$' false.log
    run credits owner "$wrong" |grep "^credits=0 verified=0 bad=$i audits=0 "
  done
  refuse 65 give owner "$wrong" "$a" 3
  refuse 65 give owner "$s" "$b" 3 "$wrong" "$a"
  test ! -f owner.7.omdn
  run credits owner "$wrong" |grep 'quarantined=1 settled=0 pending=0'
  if grep -q '^OMDN01|' owner.*.omdn; then exit 1; fi
  echo 'PASS forged_credit=0 across three changed activations with valid frame digests' ;;
yield)
  for x in $extra; do
    who=$(run key "$x")
    serve alternate spare "$b" "$bin"
    backup=$pid
    serve interrupt "$x" "$a" "$d/guard-fixture"
    run give owner "$who" "$a" 3 "$s" "$b" >result 2>client.log
    rc=0;wait "$pid" || rc=$?
    test "$rc" = 76
    wait "$backup"
    cmp mono result
    grep -q '^yield at position=4$' interrupt.log
    if test "$x" = battery;then grep -q '^pause reason=2$' interrupt.log;fi
    grep -q '^completed positions=12$' alternate.log
    echo "$x"
    timeout -k 2 8 ${OI_EMULATOR:+"$OI_EMULATOR"} "$d/guard" "$(sed -n 's/^injected at ns=//p' interrupt.log)" "$(sed -n 's/^standby committed at ns=//p' client.log)" "$(sed -n 's/^local yield ns=//p' interrupt.log)"
    run credits owner "$who" |grep '^credits=0 verified=0 bad=0 audits=0 '
  done
  run credits owner "$s" |grep '^credits=4 verified=4 bad=0 .* settled=4 pending=0$'
  echo 'PASS four yields, single settlement per job, all 384 logits each' ;;
race)
  serve paid worker "$a" "$bin"
  run give owner "$k" "$a" 3 >answer 2>give.log
  wait "$pid";cmp mono answer
  run ticket worker 3 "$s" >drop
  run pause spare
  serve held spare "$b" "$bin"
  refuse 76 spend owner "$s" "$b" <drop
  rc=0;wait "$pid" || rc=$?;test "$rc" = 76
  grep -q '^pause reason=6$' held.log
  run resume spare
  run credits owner "$k" |grep '^credits=1 verified=1 bad=0 .* settled=1 pending=0$'
  refuse 74 spend owner "$s" "$b" <drop
  run ticket worker 3 "$s" >one
  run ticket worker 3 "$s" >two
  serve paid spare "$b" "$bin"
  run spend owner "$s" "$b" <one >r1 2>r1.log & p1=$!
  run spend owner "$s" "$b" <two >r2 2>r2.log & p2=$!
  ret1=0; ret2=0
  wait "$p1" || ret1=$?
  wait "$p2" || ret2=$?
  wait "$pid"
  case "$ret1/$ret2" in
    0/65|0/74) cmp r1 mono;test ! -s r2 ;;
    65/0|74/0) cmp r2 mono;test ! -s r1 ;;
    *) echo "concurrent results $ret1 $ret2" >&2;exit 1 ;;
  esac
  run credits owner "$k" |grep '^credits=0 verified=1 bad=0 .* settled=2 pending=0$'
  run credits owner "$s" |grep '^credits=1 verified=1 bad=0 '
  refuse 74 cancel-job owner
  # Copy this throwaway history up to the reservation to model a crash.
  mkdir recovery
  cp owner.seed owner.*.ompl owner.[12345].omdn recovery/
  run check-ledger recovery/owner |grep 'pending=1'
  refuse 74 spend recovery/owner "$s" "$b" <one
  run cancel-job recovery/owner
  run credits recovery/owner "$k" |grep '^credits=1 verified=1 bad=0 .* pending=0'
  refuse 74 cancel-job recovery/owner
  run ledger-seal owner >witness
  run verify-ledger-seal owner <witness
  refuse 74 verify-ledger-seal recovery/owner <witness
  run pool-seal owner >roster-head
  refuse 61 verify-ledger-seal owner <roster-head
  echo 'PASS pause refund, simultaneous spend exclusion and abandoned job recovery' ;;
esac

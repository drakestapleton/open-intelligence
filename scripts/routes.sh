#!/bin/sh
# Host-only transport gate. Each group can be run in a separate CPU window.
set -eu
cd "$(dirname "$0")/.."
arch=${1:?target}
part=${2:-all}
out=${OUT_DIR:-build/$arch}
bin="$out/open-intelligence"
case "$arch" in
  a64linux|a64macos) unset OI_EMULATOR ;;
  x86linux) OI_EMULATOR=$(command -v qemu-x86_64); export OI_EMULATOR ;;
  *) exit 64 ;;
esac
case "$part" in all|units|transport|private|stock) ;; *) exit 64 ;; esac
run_test() { timeout -k 5 44 ${OI_EMULATOR:+"$OI_EMULATOR"} "$@"; }
test -x "$bin"
if [ "$part" = units ] || [ "$part" = all ]; then
  scripts/build.sh "$arch" socket_slot
  run_test "$out/socket_slot"
  rc=0; run_test "$out/socket_slot" negative || rc=$?
  test "$rc" = 69
  for name in datagram tunnel opaque broker channel zeroip; do
    scripts/build.sh "$arch" "$name"
    run_test "$out/$name"
    rc=0; run_test "$out/$name" negative || rc=$?
    test "$rc" = 61
  done
  scripts/build.sh "$arch" capture
  scripts/build.sh "$arch" acvp
  dir=$(mktemp -d "$out/kat.XXXXXXXX")
  run_test "$out/acvp" <tests/vectors/selected.txt >"$dir/good"
  grep -F 'cases 5 calls 5 mismatches 0' "$dir/good"
  sed 's/^K e/K f/' tests/vectors/selected.txt >"$dir/bad"
  rc=0; run_test "$out/acvp" <"$dir/bad" >"$dir/log" || rc=$?
  test "$rc" = 1
  grep -F 'cases 5 calls 5 mismatches 1' "$dir/log"
  if [ -n "${EV:-}" ]; then scripts/replay.sh transport; else echo 'NOT_RUN transport proof replay requires EV'; fi
  echo "PASS $arch transport components"
fi
if [ "$part" = transport ] || [ "$part" = all ]; then
  if [ "$part" = transport ]; then scripts/build.sh "$arch" capture; fi
  timeout -k 5 105 tests/transport.sh "$bin"
fi
if [ "$part" = private ] || [ "$part" = all ]; then
  timeout -k 5 105 tests/private.sh "$bin"
  timeout -k 5 82 tests/checkpoint.sh "$bin"
  if [ -z "${BAZINGA:-}" ]; then echo 'NOT_RUN optional Bazinga side store requires BAZINGA'; fi
fi
if [ "$arch" = x86linux ] && { [ "$part" = all ] || [ "$part" = stock ]; }; then
  d=$(mktemp -d "$out/stock.XXXXXXXX")
  OUT_DIR="$d" OI_X86_EMITTER=stock scripts/build.sh "$arch"
  cmp "$out/open-intelligence.om" "$d/open-intelligence.om"
  wc -c "$d/open-intelligence" "$bin"
  for args in 'model' '--help' 'tile local info' 'logits builtin 12 3' 'logits builtin 64 31 --reference'; do
    run_test "$d/open-intelligence" $args >"$d/stock"
    run_test "$bin" $args >"$d/compact"
    cmp "$d/stock" "$d/compact"
  done
  echo 'PASS x86 call emitter parity'
fi
echo "GATE M3 $part PASS $arch"

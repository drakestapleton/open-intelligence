#!/bin/sh
# Local IPC only. The same native executable owns planning, verification,
# tensor math and sampling in every process. No shell data transformations.
set -eu
umask 077
bin=$1
d=$(mktemp -d)
kids=
cleanup() {
  for k in $kids; do kill -TERM "$k" 2>/dev/null || :; done
  for k in $kids; do wait "$k" 2>/dev/null || :; done
  rm -rf "$d"
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM
oi() { ${OI_EMULATOR:+"$OI_EMULATOR"} "$bin" "$@"; }
expect() {
  wanted=$1
  shift
  rc=0
  "$@" > "$d/refusal" 2>"$d/refusal.err" || rc=$?
  if [ "$rc" != "$wanted" ] || [ -s "$d/refusal" ]; then
    echo "wanted exit $wanted with no output, got $rc" >&2
    exit 1
  fi
}
for i in 0 1 2 3; do
  mkdir "$d/layer-$i"
  oi layer "$d/layer-$i" "$i"
  test "$(find "$d/layer-$i" -type f | wc -l | tr -d ' ')" = 1
  mkfifo "$d/$i.request" "$d/$i.response"
done
oi slice "$d/layer-2" 2 3 > "$d/slice"
grep -Fx 'layer=2 bytes=2984 sha256=915bc5d7801a411a82705d376b70687498dd7529e2fc152aa46a3a0e7a669947' "$d/slice"
test "$(wc -l < "$d/slice" | tr -d ' ')" = 1
mkdir "$d/peer"
oi send-layer "$d/layer-2" 2 > "$d/wire"
test "$(wc -c < "$d/wire" | tr -d ' ')" = 2984
expect 61 oi receive-layer "$d/peer" 1 < "$d/wire"
head -c 2983 "$d/wire" > "$d/truncated"
expect 61 oi receive-layer "$d/peer" 2 < "$d/truncated"
cat "$d/wire" "$d/wire" > "$d/trailing"
expect 61 oi receive-layer "$d/peer" 2 < "$d/trailing"
test -z "$(ls -A "$d/peer")"
oi receive-layer "$d/peer" 2 < "$d/wire"
expect 73 oi receive-layer "$d/peer" 2 < "$d/wire"
cmp "$d/wire" "$d/peer/"*.safetensors
oi slice "$d/peer" 2 3 > "$d/observed"
cmp "$d/slice" "$d/observed"
echo 'PASS one shard on wire and on disk, 2984 bytes, wrong layer, short and trailing inputs rejected'
expect 66 oi slice "$d/layer-2" 1 3
expect 61 oi slice "$d/layer-2" 2 2
expect 73 oi layer "$d/layer-2" 2
oi logits builtin 12 3 > "$d/mono"
oi logits builtin 12 3 --reference > "$d/reference"
cmp "$d/mono" "$d/reference"
expect 64 oi logits builtin 12 3 --simulate apple-m
expect 64 oi logits builtin 12 3 --device intel-xe2
expect 64 oi logits builtin 12 3 --device amd-rdna4 64 0
expect 69 oi logits builtin 12 3 --device amd-rdna4
expect 69 oi stage builtin 0 1 --device intel-xe2-spv 2 1
expect 69 oi stage builtin 1 3 --device sm121
expect 64 oi stage builtin 1 3 --device sm121 0
expect 64 oi pipeline "$d" 12 3 --profiles amd-rdna4 intel-xe2-spv local unknown
expect 64 oi pipeline "$d" 12 3 --simulate amd-rdna4 intel-xe2-spv intel-xe2 invalid
test "$(wc -c < "$d/mono" | tr -d ' ')" = 1536
want=bfd961a2ebd96b7f8a1a73336b1fadd50886ed08d08b0d63eb73ee89f2a6a631
test "$(shasum -a 256 "$d/mono" | cut -d' ' -f1)" = "$want"
oi logits builtin 12 4 > "$d/alternate"
if cmp -s "$d/mono" "$d/alternate"; then exit 1; fi
for mode in direct audited mixed profiles; do
  for i in 0 1 2 3; do
    set --
    if [ "$mode" = mixed ]; then
      case "$i" in
        0) set -- --simulate amd-rdna4 ;;
        1) set -- --simulate intel-xe2-spv ;;
        2) set -- --simulate intel-xe2 ;;
        3) set -- --simulate sm121 ;;
      esac
    fi
    if [ "$mode" = profiles ]; then
      case "$i" in
        0) set -- --reference ;;
        1) set -- --simulate intel-xe2-spv ;;
        3) set -- --simulate sm121 ;;
      esac
    fi
    ${OI_EMULATOR:+"$OI_EMULATOR"} "$bin" stage "$d/layer-$i" "$i" "$((i + 1))" "$@" <"$d/$i.request" >"$d/$i.response" &
    kids="$kids $!"
  done
  case "$mode" in
    direct) oi pipeline "$d" 12 3 > "$d/$mode" ;;
    audited) oi pipeline "$d" 12 3 --audit > "$d/$mode" ;;
    mixed) oi pipeline "$d" 12 3 --simulate amd-rdna4 intel-xe2-spv intel-xe2 sm121 --audit > "$d/$mode" ;;
    profiles) oi pipeline "$d" 12 3 --profiles reference intel-xe2-spv local sm121 --audit > "$d/$mode" ;;
  esac
  for k in $kids; do wait "$k"; done
  kids=
  cmp "$d/mono" "$d/$mode"
  echo "PASS four workers mode=$mode tokens=12 logits=384 max_ulp=0 sha256=$want"
done
# A valid digest over a one-bit change must still fail the independent audit.
for fault in alter-output alter-certificate; do
  for i in 0 1 2 3; do
    if [ "$i" = 1 ]; then
      set -- "${bin%/*}/worker" "$fault"
    else
      set -- "$bin" stage "$d/layer-$i" "$i" "$((i + 1))" --reference
    fi
    ${OI_EMULATOR:+"$OI_EMULATOR"} "$@" <"$d/$i.request" >"$d/$i.response" &
    kids="$kids $!"
  done
  expect 61 oi pipeline "$d" 1 3 --profiles reference reference reference reference --audit
  set -- $kids
  wait "$1"; wait "$2"
  for k in "$3" "$4";do
    rc=0;wait "$k" || rc=$?
    test "$rc" = 61
  done
  kids=
  echo "PASS independent audit $fault valid digest refused rc=61 before stage 2"
done
# First packed weight byte in the pinned layer 2 is octal 274. Change bit 0.
set -- "$d/layer-2/"*.safetensors
printf '\275' | dd of="$1" bs=1 seek=264 conv=notrunc 2>/dev/null
expect 61 oi slice "$d/layer-2" 2 3
expect 61 oi stage "$d/layer-2" 2 3 < /dev/null
mkdir "$d/bad"
expect 61 oi receive-layer "$d/bad" 2 < "$1"
test -z "$(ls -A "$d/bad")"
echo 'PASS altered slice rejected before the first request rc=61'

#!/bin/sh
# Offline package checks only. Real devices are absent in the private
# namespaces used for the two refusal controls. Never acquire a GPU here.
set -eu
cd "$(dirname "$0")/.."
arch=${1:?a64linux or x86linux}
case "$arch" in
  a64linux|x86linux) ;;
  *) exit 64 ;;
esac
base=${OUT_DIR:-build/$arch}
case "$base" in /*) ;; *) base="$PWD/$base" ;; esac
static="$base/open-intelligence"
test -x "$static"
if readelf -d "$static" | grep -q '(NEEDED)'; then exit 61; fi
case "$arch" in
  a64linux) modes="gb10 opencl" ;;
  x86linux) modes=opencl ;;
esac
for mode in $modes; do
  out="$base-$mode"
  OUT_DIR="$out" OI_DRIVER="$mode" scripts/build.sh "$arch"
  bin="$out/open-intelligence"
  readelf -d "$bin" >"$out/dynamic.txt"
  case "$mode" in
    opencl)
      test "$(grep -c '(NEEDED)' "$out/dynamic.txt")" = 1
      grep -F 'Shared library: [libOpenCL.so.1]' "$out/dynamic.txt"
      profiles='amd-rdna4 intel-xe2-spv' ;;
    gb10)
      if grep -q '(NEEDED)' "$out/dynamic.txt"; then exit 61; fi
      profiles=sm121 ;;
  esac
  echo "PASS package $arch $mode, no physical launch"
  if [ "$arch" = x86linux ] && [ -z "${OI_X86_ICD_ROOT:-}" ];then
    echo 'NOT_RUN x86 isolated driver controls require OI_X86_ICD_ROOT'
    continue
  fi
  if ! command -v bwrap >/dev/null; then
    echo "NOT_RUN isolated driver controls require bubblewrap"
    continue
  fi
  if [ "$arch" = a64linux ] && [ "$mode" = opencl ] && [ ! -e /usr/lib/aarch64-linux-gnu/libOpenCL.so.1 ]; then
    echo "NOT_RUN no host OpenCL ICD loader"
    continue
  fi
  d=$(mktemp -d "$out/isolated.XXXXXXXX")
  mkdir "$d/empty"
  isolated() {
    if [ "$arch" = x86linux ];then
      set -- --ro-bind "$OI_X86_ICD_ROOT" /x86 -- qemu-x86_64 -L /x86 -E LD_LIBRARY_PATH=/lib /oi "$@"
    else
      set -- -- /oi "$@"
    fi
    timeout -k 4 24 bwrap --ro-bind /usr /usr --symlink usr/lib /lib --symlink usr/bin /bin \
      --dev /dev --proc /proc --ro-bind "$d/empty" /empty --setenv OCL_ICD_VENDORS /empty \
      --ro-bind "$bin" /oi --unshare-net "$@"
  }
  isolated logits builtin 12 3 --reference >"$d/base"
  test "$(shasum -a 256 "$d/base" |cut -d' ' -f1)" = bfd961a2ebd96b7f8a1a73336b1fadd50886ed08d08b0d63eb73ee89f2a6a631
  for chip in $profiles;do
    rc=0
    isolated logits builtin 1 3 --device "$chip" >"$d/$chip.out" 2>"$d/$chip.err" || rc=$?
    test "$rc" = 69 && test ! -s "$d/$chip.out" || exit 61
    grep -q 'Requested GPU profile unavailable' "$d/$chip.err"
    rc=0
    isolated stories run /empty 1 --scores --device "$chip" 0 0 </dev/null >"$d/$chip.text" 2>"$d/$chip.log" || rc=$?
    test "$rc" = 69 && test ! -s "$d/$chip.text" || exit 61
    grep -q 'cannot execute the selected tile program' "$d/$chip.log"
    echo "PASS no device $chip both models rc=69"
  done
done

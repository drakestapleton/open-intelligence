#!/bin/sh
# Local generation only. No driver or GPU is opened during these gates.
set -eu
cd "$(dirname "$0")/.."
arch=${1:?target}
out=${OUT_DIR:-build/$arch}
bin=$(cd "$out" && pwd)/open-intelligence
d=$(mktemp -d "$out/tiles.XXXXXXXX")
mkdir -p "$d/seed/ng/target" "$d/scratch"
cp compiler/vendor/seed/ng/target/chips.tsv "$d/seed/ng/target"
for tool in pack tilec gate; do
  scripts/compiler.sh "$tool" "$d"
done
timeout -k 10 55 "$d/pack" > "$d/catalog.om"
cmp "$d/catalog.om" src/gpu/catalog.om
cd "$d"
timeout -k 10 55 ./tilec selftest > selftest.log
grep -F 'TILEC_SELFTEST PASS positive=57 controls=23/23' selftest.log
timeout -k 10 55 ./gate > gate.log
grep -F 'TILE_UNIFIED_GATE PASS locks=3/3 positive=61 spv=10/10 xe_isa=8/8 sm121=4/4 sm90=7/7' gate.log
app() { timeout -k 10 30 ${OI_EMULATOR:+"$OI_EMULATOR"} "$bin" tile "$@"; }
app local info
for name in apple-m grace-x925 arm-linux-a64 amd-rdna4 intel-xe2-spv intel-xe2 sm121; do
  chip=$name
  case "$name" in
    apple-m|grace-x925|arm-linux-a64) emitter=emit-a64 ;;
    amd-rdna4) emitter=emit-spv ;;
    intel-xe2-spv) emitter=emit-spv; chip=intel-xe2 ;;
    intel-xe2) emitter=emit-xe ;;
    sm121) emitter=emit-sm121 ;;
  esac
  timeout -k 10 35 ./tilec "$emitter" --chip "$chip" --op mxfp4_moe_gemm --out "$name.bin" --cert "$name.om3c" >"$name.log"
  test "$(wc -c <"$name.om3c" |tr -d ' ')" = 96
  app "$name" certificate > "$name.observed"
  cmp "$name.om3c" "$name.observed"
  app "$name" check <"$name.bin"
  if [ "$emitter" != emit-a64 ]; then
    app "$name" program > "$name.program"
    cmp "$name.bin" "$name.program"
  fi
  cp "$name.bin" "$name.mut"
  printf '\377' >> "$name.mut"
  rc=0
  app "$name" check <"$name.mut" > "$name.fail" 2>"$name.reason" || rc=$?
  test "$rc" = 61 && test ! -s "$name.fail" || exit 1
  if [ "$emitter" = emit-spv ]; then
    if command -v spirv-val >/dev/null 2>&1; then
      timeout -k 10 30 spirv-val --target-env opencl2.2 "$name.bin"
      echo "PASS spirv-val $name"
    else
      echo "NOT_RUN spirv-val $name (validator unavailable on this host)"
    fi
  fi
  printf 'PASS tilec %s proof and artifact match, altered payload refused\n' "$name"
done
shasum -a 256 ./*.bin ./*.om3c >artifacts.sha256

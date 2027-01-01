#!/bin/sh
# Host build orchestration only. Product code is one assembled seeded OM-2 unit.
set -eu
cd "$(dirname "$0")/.."
case "${1:-native}" in
  native)
    case "$(uname -sm)" in
      'Darwin arm64') arch=a64macos ;;
      'Linux aarch64') arch=a64linux ;;
      *) echo 'Use the pinned AArch64 compiler to cross-compile x86linux.' >&2; exit 64 ;;
    esac ;;
  a64linux|x86linux|a64macos) arch=$1 ;;
  *) exit 64 ;;
esac
case "${2:-open-intelligence}" in
  open-intelligence) name=open-intelligence; main=src/main.om ;;
  guard-fixture) name=guard-fixture; main=src/main.om ;;
  tray_macos) test "$arch" = a64macos || exit 64; name=$2; main=tests/$name.om ;;
  tray_linux) test "$arch" != a64macos || exit 64; name=$2; main=tests/$name.om ;;
  http_request|http_response|stream|chat_request|studio_score|tesseract|stories_capture|stories_wire|stories_forward|stories_project|stories_layout|stories_store|stories_tokenizer) name=$2; main=tests/$name.om ;;
  acvp) name=acvp; main=tests/vectors/driver.om ;;
  socket_slot) name=socket_slot; main=tests/socket_slot.om ;;
  share|crypto|firewall|manifest|invite|admission|tile|wire|shard|worker|stage|tiny_hashes|program|arm|ocl|datagram|tunnel|opaque|broker|zeroip|ledger|guard|channel|capture) name=$2; main=tests/$name.om ;;
  *) exit 64 ;;
esac
case "$arch" in
  a64macos) compiler=${OMC_MAC:-"$HOME/.local/bin/omc"}; key=macos-sha256 ;;
  *) compiler=${OMC:-"$HOME/.local/bin/omc"}; key=omc-sha256 ;;
esac
expected=$(sed -n "s/^$key //p" omc.lock)
got=$(shasum -a 256 "$compiler" | cut -d' ' -f1)
test -n "$expected" && test "$got" = "$expected" || { echo "Pin mismatch for $arch ($got)" >&2; exit 3; }
driver=${OI_DRIVER:-static}
case "$driver" in
  static) dir=${OUT_DIR:-"build/$arch"} ;;
  opencl)
    test "$arch" != a64macos && test "$name" = open-intelligence || exit 64
    dir=${OUT_DIR:-"build/$arch-opencl"} ;;
  gb10)
    test "$arch" = a64linux && test "$name" = open-intelligence || exit 64
    dir=${OUT_DIR:-"build/$arch-gb10"} ;;
  *) exit 64 ;;
esac
mkdir -p "$dir"
stage=$(mktemp -d "$dir/compile.XXXXXXXX")
# The scanner recognizes OM-2 on the first line. Only the target directive differs.
units=src/core.units
network=no
case "$name" in
  crypto|firewall|manifest|invite|admission) ;;
  datagram|tunnel|opaque|broker) network=yes; units="$units src/net.units" ;;
  share) network=yes; units="$units src/net.units src/share.units" ;;
  zeroip) network=yes; units="$units src/net.units src/zeroip.units" ;;
  guard|guard-fixture|ledger|channel|capture|open-intelligence|http_request|http_response|stream|chat_request|studio_score|tesseract|tray_macos|tray_linux|stories_*)
    network=yes
    units="$units src/pipeline.units src/net.units src/zeroip.units src/channel.units src/ledger.units"
    if [ "$arch" = a64macos ]; then units="$units src/mac.units"
    else units="$units src/guard.units"; fi ;;
  *) units="$units src/pipeline.units" ;;
esac
case "$name" in
  open-intelligence|guard-fixture|http_request|http_response|stream|chat_request|studio_score|tesseract|tray_macos|tray_linux|stories_*) units="$units src/studio.units src/stories.units src/share.units" ;;
esac
case "$driver/$name" in
  static/acvp)
    set -- src/vendor/zeroip/sha3.om src/vendor/zeroip/mlkem.om ;;
  static/socket_slot)
    set -- src/net/socket_slot.om ;;
  gb10/*)
    shasum -a 256 -c compiler/vendor.sha256 >/dev/null
    set -- $(cat src/gb10.units) $(sed 's@^src/gpu/device_none.om$@src/gpu/device_gb10.om@' $units) ;;
  opencl/*)
    shasum -a 256 -c compiler/vendor.sha256 >/dev/null
    sed '/^om2$/d' compiler/vendor/gpu/spirv/icd_slot.om >"$stage/slot.om"
    set -- "$stage/slot.om" $(sed 's@^src/gpu/device_none.om$@src/gpu/device_opencl.om@' $units) ;;
  static/ocl)
    set -- tests/ocl_mock.om $(sed 's@^src/gpu/device_none.om$@src/gpu/device_opencl.om@' $units) ;;
  *) if [ "$arch" = a64macos ]; then
       set -- $(sed 's@^src/net/plat_linux.om$@src/net/plat_macos.om@' $units)
     else
       set -- $(cat $units)
     fi ;;
esac
case "$name" in
  capture|stories_capture) set -- "$@" tests/capture_common.om ;;
esac
if [ "$name" = guard-fixture ]; then
  set -- $(printf '%s\n' "$@" | sed 's@^src/host/guard_inputs.om$@tests/guard_inputs.om@')
fi
scripts/assemble.sh a64linux "$@" "$main" > "$stage/unit.om"
timeout -k 10 60 omega-inspector scan "$stage/unit.om" --strict --json
if [ "$name" = open-intelligence ]; then
  scripts/inspect.sh "$stage" "$@" "$main"
fi
{
  if [ "$arch" != a64linux ]; then printf 'target %s\n' "$arch"; fi
  cat "$stage/unit.om"
} > "$stage/source.om"
case "$arch/${OI_X86_EMITTER:-compact}" in
  x86linux/compact)
    scripts/compact.sh "$compiler" "$stage"
    timeout -k 10 60 "$stage/compact" < "$stage/source.om" > "$stage/$name"
    rm "$stage/compact" ;;
  x86linux/stock|a64linux/*|a64macos/*)
    timeout -k 10 60 "$compiler" < "$stage/source.om" > "$stage/$name" ;;
  *) exit 64 ;;
esac
test -s "$stage/$name"
case "$arch/$name" in
  a64*/open-intelligence|a64*/arm)
    scripts/compiler.sh neon "$stage"
    mv "$stage/$name" "$stage/portable"
    case "${OI_ARM_PROFILE:-auto}" in
      auto) set -- ;;
      grace-x925) test "$arch" = a64linux; set -- grace-x925 ;;
      *) exit 64 ;;
    esac
    timeout -k 10 50 "$stage/neon" "$@" <"$stage/portable" >"$stage/$name"
    test -s "$stage/$name"
    rc=0
    timeout -k 10 50 "$stage/neon" "$@" <"$stage/$name" >"$stage/relink" 2>"$stage/refusal" || rc=$?
    test "$rc" = 61 && test ! -s "$stage/relink" || exit 61
    rm "$stage/portable" "$stage/relink" "$stage/refusal" "$stage/neon" "$stage/neon.om" "$stage/neon.scan.json"
    ;;
esac
if [ "$network" = yes ]; then
  scripts/compiler.sh network "$stage"
  mv "$stage/$name" "$stage/portable"
  timeout -k 10 45 "$stage/network" <"$stage/portable" >"$stage/$name"
  test -s "$stage/$name"
  rc=0
  timeout -k 10 45 "$stage/network" <"$stage/$name" >"$stage/relink" 2>"$stage/refusal" || rc=$?
  test "$rc" = 1 && test ! -s "$stage/relink" || exit 61
  rm "$stage/portable" "$stage/relink" "$stage/refusal" "$stage/network" "$stage/network.om" "$stage/network.scan.json"
fi
if [ "$arch" = a64macos ] && grep -q '^fn macBridge ' "$stage/unit.om"; then
  scripts/compiler.sh framework "$stage"
  mv "$stage/$name" "$stage/unbound"
  timeout -k 10 45 "$stage/framework" <"$stage/unbound" >"$stage/$name"
  rc=0
  timeout -k 10 45 "$stage/framework" <"$stage/$name" >"$stage/relink" 2>"$stage/refusal" || rc=$?
  test "$rc" = 1 && test ! -s "$stage/relink" || exit 61
  rm "$stage/unbound" "$stage/relink" "$stage/refusal" "$stage/framework" "$stage/framework.om" "$stage/framework.scan.json"
fi
if [ "$driver" = opencl ]; then
  scripts/compiler.sh icd "$stage"
  mv "$stage/$name" "$stage/raw"
  timeout -k 10 50 "$stage/icd" <"$stage/raw" >"$stage/$name"
  test -s "$stage/$name"
  rc=0
  timeout -k 10 50 "$stage/icd" <"$stage/$name" >"$stage/relink" 2>"$stage/refusal" || rc=$?
  test "$rc" = 1 && test ! -s "$stage/relink" || exit 61
  rm "$stage/slot.om" "$stage/raw" "$stage/icd" "$stage/icd.om" "$stage/icd.scan.json" "$stage/relink" "$stage/refusal"
fi
chmod 755 "$stage/$name"
if [ "$arch" = a64macos ]; then
  codesign --force --sign - "$stage/$name"
  codesign --verify --strict "$stage/$name"
fi
mv "$stage/source.om" "$dir/$name.om"
mv "$stage/$name" "$dir/$name"
rm "$stage/unit.om"
rmdir "$stage"
printf '%s %s compiler=%s\n' "$arch" "$name" "$got"
(cd "$dir" && shasum -a 256 "$name.om" "$name" > "$name.sha256")
cat "$dir/$name.sha256"
if [ "$name" = open-intelligence ]; then
  cp "$dir/$name.sha256" "$dir/SHA256SUMS.txt"
fi

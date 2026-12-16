#!/bin/sh
# Host-only assembly of the pinned, seeded tile compiler and independent gate.
set -eu
cd "$(dirname "$0")/.."
tool=${1:?pack, neon, icd, network, tilec or gate}
dir=${2:?output directory}
case "$tool" in
  pack) tail='compiler/frame.om compiler/pack.om' ;;
  neon) tail='compiler/frame.om src/gpu/catalog.om compiler/neon.om' ;;
  icd) tail='src/core/hex.om compiler/icd.om' ;;
  network) tail='src/vendor/net/sha256.om src/core/hex.om compiler/link.om compiler/network.om' ;;
  framework) tail='src/vendor/net/sha256.om src/core/hex.om compiler/link.om compiler/framework.om' ;;
  tilec) tail=compiler/vendor/gpu/tile/tilec.om ;;
  gate) tail='compiler/vendor/seed/ng/verify/egp3_checker.om compiler/vendor/gpu/tile/gate.om' ;;
  *) exit 64 ;;
esac
case "$(uname -sm)" in
  'Darwin arm64') key=macos-sha256; target=a64macos ;;
  'Linux aarch64') key=tile-compiler-sha256; target=a64linux ;;
  *) exit 3 ;;
esac
omc=${TILE_OMC:-"$HOME/.local/bin/omc"}
if [ "$target" = a64linux ]; then omc=${TILE_OMC:-${OMC:-"$omc"}}; fi
want=$(sed -n "s/^$key //p" omc.lock)
test -n "$want" && test "$(shasum -a 256 "$omc" | cut -d' ' -f1)" = "$want" || exit 3
shasum -a 256 -c compiler/vendor.sha256 >/dev/null
mkdir -p "$dir"
d=$(mktemp -d "$dir/compile.XXXXXXXX")
# Hoist top-level declarations. Keep the upstream CLI's temporary fixtures
# private to the test directory. No change to the checked-in vendor tree.
if [ "$tool" = icd ] || [ "$tool" = network ] || [ "$tool" = framework ]; then
  set -- $tail
else
  set -- $(cat compiler/tile.units) $tail
fi
{
  printf 'om2\n'
  grep -hE '^(global|text|const) ' "$@"
  grep -hvE '^(om2$|(global|text|const) )' "$@"
} >"$d/joined.om"
sed 's|"/tmp/omega_|"scratch/omega_|g' "$d/joined.om" >"$d/unit.om"
timeout -k 10 45 omega-inspector scan "$d/unit.om" --strict --json >"$d/scan.json"
{
  if [ "$target" = a64macos ]; then printf 'target a64macos\n'; fi
  cat "$d/unit.om"
} >"$d/tool.om"
timeout -k 10 60 "$omc" <"$d/tool.om" >"$d/tool"
test -s "$d/tool"
chmod 755 "$d/tool"
if [ "$target" = a64macos ]; then
  codesign --force --sign - "$d/tool"
  codesign --verify --strict "$d/tool"
fi
mv "$d/tool" "$dir/$tool"
mv "$d/tool.om" "$dir/$tool.om"
mv "$d/scan.json" "$dir/$tool.scan.json"
rm "$d/joined.om" "$d/unit.om"
rmdir "$d"
printf 'tile compiler %s host=%s sha256=%s\n' "$tool" "$target" "$want"

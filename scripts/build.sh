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
  crypto|firewall|manifest|invite|admission) name=$2; main=tests/$name.om ;;
  *) exit 64 ;;
esac
case "$arch" in
  a64macos) compiler=${OMC_MAC:-"$HOME/.local/bin/omc"}; key=macos-sha256 ;;
  *) compiler=${OMC:-"$HOME/workspace/omega-mv/seed/out/omc"}; key=omc-sha256 ;;
esac
expected=$(sed -n "s/^$key //p" omc.lock)
got=$(shasum -a 256 "$compiler" | cut -d' ' -f1)
test -n "$expected" && test "$got" = "$expected" || { echo "Pin mismatch for $arch ($got)" >&2; exit 3; }
dir=${OUT_DIR:-"build/$arch"}
mkdir -p "$dir"
stage=$(mktemp -d "$dir/compile.XXXXXXXX")
# The scanner recognizes OM-2 on the first line. Only the target directive differs.
scripts/assemble.sh a64linux $(cat src/core.units) "$main" > "$stage/unit.om"
timeout -k 10 60 omega-inspector scan "$stage/unit.om" --strict --json
{
  if [ "$arch" != a64linux ]; then printf 'target %s\n' "$arch"; fi
  cat "$stage/unit.om"
} > "$stage/source.om"
timeout -k 10 60 "$compiler" < "$stage/source.om" > "$stage/$name"
test -s "$stage/$name"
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

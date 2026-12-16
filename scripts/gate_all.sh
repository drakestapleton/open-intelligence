#!/bin/sh
# Host orchestration for the public acceptance tests. Every verdict depends on process exit.
set -eu
cd "$(dirname "$0")/.."
arch=${1:-native}
if [ "$arch" = native ]; then
  case "$(uname -sm)" in
    'Darwin arm64') arch=a64macos ;;
    'Linux aarch64') arch=a64linux ;;
    *) exit 64 ;;
  esac
fi
d=${OUT_DIR:-"build/$arch"}
unset OI_EMULATOR
if [ "$arch" = x86linux ]; then
  OI_EMULATOR=$(command -v qemu-x86_64)
  export OI_EMULATOR
fi
for unit in crypto firewall manifest invite admission open-intelligence; do
  scripts/build.sh "$arch" "$unit"
  if [ "$unit" != open-intelligence ]; then
    timeout -k 10 60 ${OI_EMULATOR:+"$OI_EMULATOR"} "$d/$unit"
  fi
done
timeout -k 10 60 tests/lifecycle.sh "$d/open-intelligence"
file "$d/open-intelligence"
wc -c "$d/open-intelligence"
echo "GATE M1 PASS $arch"

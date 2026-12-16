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
stage=${2:-all}
case "$stage" in all|1|2|3|3-units|3-transport|3-private|3-stock) ;; *) exit 64 ;; esac
if [ "$stage" = all ] || [ "$stage" = 1 ]; then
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
fi
if [ "$stage" = all ] || [ "$stage" = 2 ]; then
for unit in tile wire shard worker stage arm program ocl; do
  scripts/build.sh "$arch" "$unit"
  timeout -k 10 40 ${OI_EMULATOR:+"$OI_EMULATOR"} "$d/$unit"
  rc=0
  timeout -k 10 40 ${OI_EMULATOR:+"$OI_EMULATOR"} "$d/$unit" negative || rc=$?
  case "$unit" in stage) test "$rc" = 77 ;; *) test "$rc" = 61 ;; esac
done
timeout -k 10 110 scripts/tiles.sh "$arch"
timeout -k 10 110 tests/pipeline.sh "$d/open-intelligence"
if [ "$arch" != a64macos ]; then
  timeout -k 10 95 scripts/drivers.sh "$arch"
fi
if [ -n "${EV:-}" ]; then
  scripts/replay.sh pool
  scripts/replay.sh stage
else
  echo 'NOT_RUN native proof replay requires EV'
fi
if [ "$arch" = a64linux ] && [ -n "${HISTORICAL_EV:-}" ]; then
  h=$(mktemp -d "$d/history.XXXXXXXX")
  scripts/check_proof.sh "$h/results"
elif [ "$arch" = a64linux ]; then
  echo 'NOT_RUN historical native replay requires HISTORICAL_EV'
fi
echo "GATE M2 pipeline PASS $arch"

fi
case "$stage" in
  all|3) scripts/routes.sh "$arch" ;;
  3-*) scripts/routes.sh "$arch" "${stage#3-}" ;;
esac

#!/bin/sh
# Exercise the platform adapters independently of the inference system.
set -eu
cd "$(dirname "$0")/.."
target=$1
case "$target" in
  a64macos) omc=${OMC_MAC:-$HOME/.local/bin/omc}; pin=macos-sha256 ;;
  a64linux|x86linux) omc=${OMC:-$HOME/.local/bin/omc}; pin=omc-sha256 ;;
  *) exit 64 ;;
esac
test "$(shasum -a 256 "$omc" |cut -d' ' -f1)" = "$(sed -n "s/^$pin //p" omc.lock)" || exit 3
d=$(mktemp -d "${OUT_DIR:-build/$target}/host.XXXXXXXX")
assemble() {
  n=$1;shift
  scripts/assemble.sh a64linux "$@" "tests/$n.om" >"$d/$n.om"
  timeout -k 3 20 omega-inspector scan "$d/$n.om" --strict --json >"$d/$n.scan"
  { if [ "$target" != a64linux ]; then echo "target $target";fi;cat "$d/$n.om"; } >"$d/$n.src"
  timeout -k 4 30 "$omc" <"$d/$n.src" >"$d/$n"
  if [ "$target" = a64macos ];then
    if [ "$n" != mac_slot ];then
      mv "$d/$n" "$d/$n.raw"
      timeout -k 4 17 "$d/framework" <"$d/$n.raw" >"$d/$n"
    fi
    codesign --force --sign - "$d/$n"
    codesign --verify --strict "$d/$n"
  fi
  chmod +x "$d/$n"
}
exec_test() { timeout -k 3 10 ${OI_EMULATOR:+"$OI_EMULATOR"} "$d/$n" "$@"; }
negative() {
  expected=$1;shift
  rc=0; exec_test "$@" || rc=$?
  test "$rc" = "$expected" || exit 61
}
if [ "$target" = a64macos ];then
  scripts/compiler.sh framework "$d"
  assemble mac_slot src/host/macos_slot.om
  exec_test
  negative 69 negative
  assemble foundation $(cat src/core.units) src/host/macos_slot.om src/host/framework_macos.om
  exec_test
  negative 61 negative
  assemble sense $(cat src/core.units) src/host/macos_slot.om src/host/framework_macos.om src/host/sense_macos.om
  exec_test
  negative 61 negative
else
  assemble linux_sense $(cat src/core.units) src/host/bus_linux.om src/host/sense_linux.om
  rc=0;exec_test || rc=$?
  case "$rc" in 0) ;; 69) echo 'NOT_RUN incomplete host sensor set, unattended worker suspended' ;; *) exit "$rc" ;; esac
  negative 61 negative
  assemble bus $(cat src/core.units) src/host/bus_linux.om
  negative 61 "$d/missing"
  if command -v dbus-daemon >/dev/null;then
    bus=$(mktemp -d /tmp/oi-bus.XXXXXXXX)
    dbus-daemon --session --nofork --address="unix:path=$bus/session" >"$d/bus.log" 2>&1 &
    server=$!
    trap 'kill -TERM "$server" 2>/dev/null || true;wait "$server" || true;rmdir "$bus" 2>/dev/null || true' EXIT
    for i in $(seq 1 100);do test ! -S "$bus/session" || break;sleep 0.01;done
    exec_test "$bus/session"
  else
    echo 'NOT_RUN desktop bus test requires dbus-daemon'
  fi
fi
echo "PASS $target platform controls"

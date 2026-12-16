#!/bin/sh
# Host QA only. Use a new test directory and an isolated desktop bus.
set -eu
target=$1
case "$2" in /*) d=$2 ;; *) d="$PWD/$2" ;; esac
umask 077
temp=$(mktemp -d "${TMPDIR:-/tmp}/oi-tray.XXXXXXXX")
cd "$temp"
watch=
job=
finish() {
  rc=$?
  for pid in "$job" "$watch";do
    if test -n "$pid";then
      kill -TERM "$pid" 2>/dev/null || true
      wait "$pid" 2>/dev/null || true
    fi
  done
  if test "$rc" != 0;then
    echo "Failed tray step $step" >&2
    for f in server.log bus.log item.log;do if test -f "$f";then tail -6 "$f";fi;done
  fi
  rm -rf "$temp"
  exit "$rc"
}
step=start
trap finish EXIT
run() { timeout -k 3 25 ${OI_EMULATOR:+"$OI_EMULATOR"} "$@"; }
run "$d/open-intelligence" create owner >state
if test "$target" = a64macos;then
  step=AppKit
  rc=0;run "$d/tray_macos" invalid || rc=$?
  test "$rc" = 64
  run "$d/tray_macos"
  test ! -f owner.1.hold
  exit 0
fi
step=parser
rc=0;run "$d/tray_linux" invalid || rc=$?
test "$rc" = 61
step=bus
address="unix:path=$PWD/bus"
dbus-daemon --session --nofork --address="$address" >bus.log 2>&1 &
watch=$!
for i in $(seq 1 100);do test -S bus && break;sleep .02;done
test -S bus
step=registration
timeout -k 3 24 ${OI_EMULATOR:+"$OI_EMULATOR"} "$d/tray_linux" >item.log 2>server.log &
job=$!
for i in $(seq 1 180);do
  grep -qs 'watcher received' item.log && break
  if ! kill -0 "$job" 2>/dev/null;then wait "$job" || echo "tray rc=$?";exit 1;fi
  sleep .025
done
grep -q 'watcher received' item.log
call() { timeout -k 3 5 gdbus call --address "$address" --dest :1.0 --object-path /StatusNotifierItem --method "$@"; }
step=properties
p=org.freedesktop.DBus.Properties
item=org.kde.StatusNotifierItem
call "$p.GetAll" "$item" >all
grep -q "open-intelligence" all
grep -q 'media-playback-pause' all
grep -q "'ItemIsMenu': <false>" all
step=refusals
if call "$p.Get" "$item" NoSuchProperty >/dev/null 2>&1;then exit 1;fi
if call "$item.Activate" 1 >/dev/null 2>&1;then exit 1;fi
test ! -e owner.1.hold
step=pause
call "$item.Activate" 1 2 >/dev/null
test -s owner.1.hold
call "$p.Get" "$item" IconName |grep 'media-playback-start'
call "$p.Get" "$item" Title |grep 'Resume sharing'
step=resume
call "$item.Activate" 4 10 >/dev/null
wait "$job"
job=
test ! -e owner.1.hold
grep 'PASS' item.log

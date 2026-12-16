#!/bin/sh
# Host QA. All adapters, renderers and inference are part of the seeded unit.
set -eu
cd "$(dirname "$0")/.."
arch=$1
stage=${2:-5}
d=${OUT_DIR:-build/$arch}
mkdir -p "$d"
case $d in /*) ;; *) d="$PWD/$d" ;; esac
case "$arch" in
  a64macos) tray=tray_macos ;;
  a64linux) tray=tray_linux ;;
  x86linux) tray=tray_linux;OI_EMULATOR=$(command -v qemu-x86_64);export OI_EMULATOR ;;
  *) exit 64 ;;
esac
exe="$d/open-intelligence"
build() { timeout -k 5 84 scripts/build.sh "$arch" "$1"; }
run() { timeout -k 5 36 ${OI_EMULATOR:+"$OI_EMULATOR"} "$@"; }
check() {
  build "$1"
  run "$d/$1"
  rc=0;run "$d/$1" negative || rc=$?
  test "$rc" = 61
}
case "$stage" in
  all|5|5-app)
    if test "$stage" != all;then build open-intelligence;fi
    (cd "$d" && shasum -a 256 -c open-intelligence.sha256)
    bytes=$(wc -c <"$exe")
    test "$bytes" -gt 0 && test "$bytes" -lt 2000000 || exit 61
    if test "$arch" = a64macos;then
      codesign --verify --strict "$exe"
      codesign -dv "$exe" 2>&1 |grep 'Signature=adhoc'
    else
      readelf -lW "$exe" >"$d/studio.elf"
      if grep -E 'INTERP|DYNAMIC' "$d/studio.elf";then exit 61;fi
      LC_ALL=C ldd "$exe" >"$d/studio.ldd" 2>&1 || test "$?" -eq 1
      grep -E 'not a dynamic executable|statically linked' "$d/studio.ldd"
    fi
    rc=0;run "$exe" tray missing-profile || rc=$?
    test "$rc" = 66
    rc=0;run "$exe" studio missing-profile --headless || rc=$?
    test "$rc" = 66
    for port in 0 443 65536 invalid;do
      rc=0;run "$exe" studio --port "$port" --headless >/dev/null || rc=$?
      test "$rc" = 64
    done
    echo "PASS app $arch bytes=$bytes" ;;
esac
case "$stage" in
  all|5|5-units)
    for name in http_request chat_request stream studio_score tesseract;do check "$name";done
    if test -n "${EV:-}";then scripts/replay.sh studio;else echo 'NOT_RUN Studio proof replay requires EV';fi
    echo "PASS $arch Studio units" ;;
esac
case "$stage" in
  all|5|5-tray)
    build "$tray"
    timeout -k 5 60 tests/tray.sh "$arch" "$d" ;;
esac
case "$stage" in
  all|5|5-web)
    build http_response
    temp=$(mktemp -d "$d/loopback.XXXXXXXX")
    port=${OI_STUDIO_QA_PORT:-18180}
    set -- --port "$port"
    timeout -k 3 20 ${OI_EMULATOR:+"$OI_EMULATOR"} "$d/http_response" "$@" >"$temp/ready" &
    listener=$!
    trap 'if test -n "$listener";then kill -TERM "$listener" 2>/dev/null || true;wait "$listener" || true;fi' EXIT
    for i in $(seq 1 150);do grep -qs 'loopback ready' "$temp/ready" && break;sleep 0.02;done
    grep -q 'loopback ready' "$temp/ready"
    rc=0;run "$d/http_response" "$@" negative || rc=$?
    test "$rc" = 61
    curl -fsS --noproxy '*' --max-time 6 "http://127.0.0.1:$port/" -o "$temp/reply"
    wait "$listener"
    listener=
    jq -e '.ok == true' "$temp/reply"
    timeout -k 5 89 tests/studio.sh "$exe"
    echo "PASS $arch Studio on loopback" ;;
esac
case "$stage" in
  all|5|5-split) timeout -k 5 89 tests/studio_split.sh "$exe" ;;
esac

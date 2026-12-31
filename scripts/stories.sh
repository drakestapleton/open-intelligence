#!/bin/sh
# Offline acceptance orchestration. Numeric work, projections, sharding,
# routing, policy, model execution and capture checks are seeded Omega.
set -eu
cd "$(dirname "$0")/.."
arch=$1
stage=${2:-6}
d=${OUT_DIR:-build/$arch}
src=${OI_STORIES_SOURCE:-build/stories260K}
case "$src" in /*) ;; *) src="$PWD/$src" ;; esac
case "$d" in /*) ;; *) d="$PWD/$d" ;; esac
case "$arch" in
  a64macos|a64linux) unset OI_EMULATOR ;;
  x86linux) OI_EMULATOR=$(command -v qemu-x86_64);export OI_EMULATOR ;;
  *) exit 64 ;;
esac
for f in stories260K.bin tok512.bin;do
  if ! test -f "$src/$f";then
    echo "Missing $f. Set OI_STORIES_SOURCE or run scripts/fetch-model.sh source build/stories260K." >&2
    exit 3
  fi
  sha=$(awk -v key="$f" '$1==key {print $2}' model.lock)
  (cd "$src" && printf '%s  %s\n' "$sha" "$f" | shasum -a 256 -c -)
done
groups='kit units model context tiles split mixed routes private web stream acp'
if test "$stage" = 6;then
  for group in $groups;do timeout -k 4 114 scripts/stories.sh "$arch" "6-$group";done
  echo "GATE M6 PASS $arch"
  exit 0
fi
app="$d/open-intelligence"
build_unit() { timeout -k 4 88 scripts/build.sh "$arch" "$1"; }
exec_unit() { timeout -k 4 46 ${OI_EMULATOR:+"$OI_EMULATOR"} "$@"; }
check_bad() {
  expected=$1;shift
  rc=0
  exec_unit "$@" >"$work/refused" 2>"$work/refused.log" || rc=$?
  if test "$rc" != "$expected";then
    tail -8 "$work/refused.log" >&2
    echo "Expected exit $expected, got $rc" >&2
    exit 61
  fi
}
check_hash() {
  printf '%s  %s\n' "$1" "$2" | shasum -a 256 -c -
}
if test "$stage" = 6-kit || ! test -x "$app";then build_unit open-intelligence;fi
(cd "$d" && shasum -a 256 -c open-intelligence.sha256)
umask 077
work=$(mktemp -d "$d/story.$stage.XXXXXXXX")
echo "$work"
kit="$work/model"
mkdir "$kit"
exec_unit "$app" stories pack "$kit" <"$src/stories260K.bin" >"$work/sha"
exec_unit "$app" stories install "$kit" tok <"$src/tok512.bin" >>"$work/sha"
exec_unit "$app" stories verify "$kit" >"$work/verified"
cmp "$work/sha" "$work/verified"
(cd "$kit" && shasum -a 256 -c "$work/sha")
case "$stage" in
  6-kit)
    for n in stories_layout stories_store stories_tokenizer;do build_unit "$n";done
    exec_unit "$d/stories_layout" <"$src/stories260K.bin" >"$work/layout"
    check_bad 61 "$d/stories_layout" negative <"$src/stories260K.bin"
    exec_unit "$d/stories_tokenizer" <"$src/tok512.bin" >"$work/tokens"
    check_bad 61 "$d/stories_tokenizer" negative <"$src/tok512.bin"
    grep -qx '403 407 261 378 ' "$work/tokens"
    for f in "$kit"/*.safetensors;do
      dd if="$f" bs=1 skip=8 count=1024 2>/dev/null |jq -e '.__metadata__.model=="stories260k"' >/dev/null
    done
    mkdir "$work/one" "$work/corrupt"
    exec_unit "$d/stories_store" stories ranges 2 >"$work/spans"
    test "$(wc -l <"$work/spans")" -eq 9
    dd if="$kit/layer2.safetensors" of="$work/body" bs=1 skip=1032 2>/dev/null
    exec_unit "$app" stories from-ranges "$work/one" 2 <"$work/body" >"$work/part"
    cmp "$kit/layer2.safetensors" "$work/one/layer2.safetensors"
    check_bad 66 "$app" stories verify "$work/one" 1
    check_bad 61 "$app" stories from-ranges "$work/one" 1 <"$work/body"
    test ! -e "$work/one/layer1.safetensors"
    check_bad 73 "$app" stories install "$work/one" 2 <"$kit/layer2.safetensors"
    check_bad 64 "$app" stories verify "$kit" 5
    cp "$kit/layer2.safetensors" "$work/broken"
    printf '\001' |dd of="$work/broken" bs=1 seek=0 conv=notrunc 2>/dev/null
    check_bad 61 "$app" stories install "$work/corrupt" 2 <"$work/broken"
    test ! -e "$work/corrupt/layer2.safetensors"
    cp "$work/broken" "$work/corrupt/layer2.safetensors"
    check_bad 61 "$app" stories verify "$work/corrupt" 2
    echo 'PASS six SafeTensors, BPE, malformed UTF-8, wrong layer, overwrite and bit-flip controls' ;;
  6-units)
    for n in stories_project stories_wire stories_capture;do build_unit "$n";done
    exec_unit "$d/stories_project" "$kit"
    check_bad 66 "$d/stories_project" "$work/absent"
    exec_unit "$d/stories_wire" "$kit"
    check_bad 61 "$d/stories_wire" "$kit" negative
    check_bad 61 "$d/stories_capture" "$kit" </dev/null
    if test -n "${EV:-}";then scripts/replay.sh stories
    else echo 'NOT_RUN native proof replay requires EV';fi ;;
  6-model)
    build_unit stories_forward
    for code in empty once dog hat;do
      case "$code" in
        empty|once) sha=c1a365a05bd7fe44afbcb2e5047405b113bfdc9b76214fe2afaedc7353604592 ;;
        dog) sha=6aecd60eb8bb7ce1b3b38f1ca27c415c336a0921e2299b5a7209a015a75414fc ;;
        hat) sha=ae47a1b6f99103695c249338cf9a246f13c156287b58fb9080de22b9b22d7f1e ;;
      esac
      case "$code" in
        empty) input='' ;; once) input='Once upon a time' ;;
        dog) input='The little dog' ;; hat) input='A girl had a red hat.' ;;
      esac
      printf %s "$input" >"$work/input"
      for mode in 1 0;do
        exec_unit "$d/stories_forward" "$kit" "$mode" <"$work/input" >"$work/$code-$mode"
        check_hash "$sha" "$work/$code-$mode"
      done
    done
    printf '\377' >"$work/badinput"
    check_bad 64 "$d/stories_forward" "$kit" 0 <"$work/badinput"
    check_bad 64 "$app" stories run "$kit" 12 <"$work/badinput"
    test ! -s "$work/refused"
    printf 'Once upon a time' >"$work/input"
    check_bad 64 "$app" stories run "$kit" 509 <"$work/input"
    test ! -s "$work/refused"
    exec_unit "$app" stories run "$kit" 44 --scores <"$work/input" >"$work/scores" 2>"$work/run.log"
    exec_unit "$app" stories run "$kit" 44 --scores --reference <"$work/input" >"$work/scalar"
    cmp "$work/scalar" "$work/scores"
    check_hash 4a717b3b7d7c3cecb327ff242cce017ba17f78669f91572b45fd834ffb0a0802 "$work/scores"
    cat "$work/run.log"
    grep -q '^trained projection tiles=129600$' "$work/run.log"
    if test "$arch" != x86linux;then grep -q '^tiles dispatched to compiled program=129600$' "$work/run.log";fi
    echo 'PASS FP32 and residual tiles against four pinned upstream greedy outputs. Exact score digest on 44 generated steps.' ;;
  6-context)
    # BOS, a space and 510 unmerged ASCII tokens. Reject any attempt to
    # advance the cache past slot 511 before emitting even one score.
    printf '%0510d' 0 |tr 0 '~' >"$work/limit"
    check_bad 64 "$app" stories run "$kit" 2 --scores <"$work/limit"
    test ! -s "$work/refused"
    timeout -k 3 108 ${OI_EMULATOR:+"$OI_EMULATOR"} "$app" stories run "$kit" 1 --scores <"$work/limit" >"$work/last" 2>"$work/last.log"
    grep -q '^positions processed=512$' "$work/last.log"
    grep -q '^trained projection tiles=1382400$' "$work/last.log"
    check_hash ff7ca56a3d49fae1b0e2b07e00fa4b74f7793659353318a85fa8d9db5e53808e "$work/last"
    if test "$arch" != x86linux;then
      exec_unit "$app" stories run "$kit" 1 --scores --reference <"$work/limit" >"$work/scalar"
      cmp "$work/scalar" "$work/last"
    fi
    echo 'PASS final context position and preflight rejection of overflow' ;;
  6-tiles)
    exec_unit "$app" stories run "$kit" 1 --scores --reference </dev/null >"$work/reference"
    check_hash e7ccd2de051d37d171c403f62f56a02ec9bd789c5dcf0ec250414673f8526de3 "$work/reference"
    for chip in amd-rdna4 intel-xe2-spv intel-xe2 sm121;do
      exec_unit "$app" stories run "$kit" 1 --scores --simulate "$chip" </dev/null >"$work/$chip" 2>"$work/$chip.log"
      grep -q '^tiles dispatched to compiled program=2700$' "$work/$chip.log"
      cmp "$work/reference" "$work/$chip"
      echo "PASS simulated $chip 2700 trained projection tiles, all 512 scores"
    done
    check_bad 64 "$app" stories run "$kit" 1 --simulate apple-m </dev/null
    test ! -s "$work/refused" ;;
  6-split|6-mixed|6-routes|6-private|6-stream)
    if ! test -x "$d/guard-fixture";then build_unit guard-fixture;fi
    if test "$stage" = 6-routes && ! test -x "$d/stories_capture";then build_unit stories_capture;fi
    timeout -k 4 94 tests/stories_network.sh "$app" "$kit" "${stage#6-}" ;;
  6-web)
    timeout -k 4 88 tests/stories_web.sh "$app" "$kit" ;;
  6-acp)
    timeout -k 4 88 tests/acp.sh "$app" "$kit" ;;
  *) exit 64 ;;
esac
echo "GATE M6 PASS $arch $stage"

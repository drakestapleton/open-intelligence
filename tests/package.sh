#!/bin/sh
# Exercise one known release archive after validating its external digest.
# The checksum file must come from a trusted checkout or release.
set -eu
umask 077
cd "${1:?release directory}"
name=open-intelligence-${2:?kit}
emulator=
case "$(uname -sm)/$2" in
  "Darwin arm64/a64macos") ;;
  "Linux aarch64/a64linux"|"Linux aarch64/a64linux-grace"|"Linux aarch64/a64linux-gb10") ;;
  "Linux aarch64/x86linux"|"Linux aarch64/x86linux-arc") emulator=$(command -v qemu-x86_64) ;;
  "Linux x86_64/x86linux"|"Linux x86_64/x86linux-arc") ;;
  *) exit 64 ;;
esac
pin=$(awk -v f="$name.tar.gz" '$2==f {print $1}' SHA256SUMS.txt)
test "${#pin}" = 64
printf '%s  %s\n' "$pin" "$name.tar.gz" |shasum -a 256 -c -
tmp=$(mktemp -d "${TMPDIR:-/tmp}/oi-release.XXXXXXXX")
trap 'cd /;rm -r "$tmp"' EXIT
tar -xzf "$name.tar.gz" -C "$tmp"
cd "$tmp/$name"
if find . ! -type d ! -type f |grep -q .;then exit 61;fi
shasum -a 256 -c CHECKSUMS.txt >../checks
grep -Fx "kit $2" BUILD.txt
printf '%s\n' BUILD.txt CHECKSUMS.txt LICENSE LICENSE-TINYLLAMAS NOTICE START.md \
  model/head.safetensors model/layer0.safetensors model/layer1.safetensors model/layer2.safetensors \
  model/layer3.safetensors model/layer4.safetensors model/tok512.bin model.lock omc.lock open-intelligence >../list
case "$2" in
  a64macos) codesign --verify --strict ./open-intelligence ;;
  a64linux-gb10) echo open-intelligence-gb10 >>../list ;;
  x86linux-arc)
    printf '%s\n' open-intelligence-opencl intel-xe2-spv.spv intel-xe2-spv.om3c amd-rdna4.spv amd-rdna4.om3c >>../list ;;
esac
LC_ALL=C sort ../list >../expected
find . -type f |sed 's|^\./||'|LC_ALL=C sort >../observed
cmp ../expected ../observed
run_kit() { timeout -k 3 36 ${emulator:+"$emulator"} ./open-intelligence "$@"; }
run_kit stories verify model >../verified
(cd model;shasum -a 256 -c ../../verified >../../slices)
printf 'Once upon a time' |run_kit stories run model 44 --scores >../scores 2>../timing
printf '%s  ../scores\n' 4a717b3b7d7c3cecb327ff242cce017ba17f78669f91572b45fd834ffb0a0802 |shasum -a 256 -c -
if test "$2" = x86linux-arc;then
  for chip in intel-xe2-spv amd-rdna4;do
    run_kit tile "$chip" certificate >../cert
    cmp "$chip.om3c" ../cert
    run_kit tile "$chip" check <"$chip.spv"
    run_kit stories run model 1 --scores --simulate "$chip" </dev/null >../step 2>../simulated
    printf '%s  ../step\n' e7ccd2de051d37d171c403f62f56a02ec9bd789c5dcf0ec250414673f8526de3 |shasum -a 256 -c -
  done
fi
printf '\001' |dd of=model/layer2.safetensors bs=1 seek=0 conv=notrunc 2>/dev/null
rc=0
run_kit stories run model 1 </dev/null >../bad 2>../refusal ||rc=$?
test "$rc" = 61 && test ! -s ../bad || exit 61
echo "PASS $name package contents, 44 positions of scores and corrupt shard refusal"

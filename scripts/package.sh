#!/bin/sh
# Offline release assembly on Arm Linux. Inputs are the qualified target
# directories from build.sh plus a fresh Apple Silicon build and its sums.
set -eu
umask 077
export LC_ALL=C TZ=UTC
cd "$(dirname "$0")/.."
test "$#" = 1 || exit 64
dest=$1
case "$dest" in /*) ;; *) dest="$PWD/$dest" ;; esac
test ! -e "$dest" && test ! -L "$dest" || exit 73
src=${OI_STORIES_SOURCE:-build/stories260K}
test "$(uname -sm)" = "Linux aarch64" || exit 64
tar --version |grep -q 'GNU tar'
sha256sum --quiet -c SHA256SUMS.txt
digest=$(sha256sum SHA256SUMS.txt|cut -d' ' -f1)
license=$(awk '$1=="llama2.c-LICENSE" {print $2}' model.lock)
printf '%s  LICENSE-TINYLLAMAS\n' "$license" |sha256sum --quiet -c -
for build in a64macos a64linux a64linux-generic a64linux-gb10 x86linux x86linux-opencl;do
  d="build/$build"
  test -x "$d/open-intelligence" && test ! -L "$d/open-intelligence" || exit 66
  (cd "$d"; sha256sum --quiet -c open-intelligence.sha256)
  test "$(wc -c <"$d/open-intelligence")" -lt 2000000 || exit 61
done
file build/a64macos/open-intelligence |grep -q 'Mach-O 64-bit.*arm64'
for flavor in a64linux a64linux-generic a64linux-gb10 x86linux x86linux-opencl;do
  app=build/$flavor/open-intelligence
  case "$flavor" in
    a64*) readelf -h "$app" |grep -q 'Machine:.*AArch64' ;;
    x86*) readelf -h "$app" |grep -q 'Machine:.*X86-64' ;;
  esac
  if test "$flavor" = x86linux-opencl;then
    readelf -d "$app" |grep -F 'Shared library: [libOpenCL.so.1]'
  elif readelf -l "$app" |grep -Eq 'INTERP|DYNAMIC';then exit 61;fi
done
cpu=build/a64linux/open-intelligence
timeout -k 3 8 "$cpu" tile local info |grep -q '^profile=1 '
timeout -k 3 8 build/a64linux-generic/open-intelligence tile local info|grep -q '^profile=2 '
scratch=$(mktemp -d "build/kit.XXXXXXXX")
trap 'rm -r "$scratch"' EXIT
mkdir "$scratch/model" "$scratch/assets"
timeout -k 3 16 "$cpu" stories pack "$scratch/model" <"$src/stories260K.bin" >"$scratch/slices"
timeout -k 3 8 "$cpu" stories install "$scratch/model" tok <"$src/tok512.bin" >>"$scratch/slices"
timeout -k 3 12 "$cpu" stories verify "$scratch/model" >"$scratch/check"
cmp "$scratch/slices" "$scratch/check"
(cd "$scratch/model";sha256sum --quiet -c ../check)
for target in a64macos a64linux a64linux-grace x86linux x86linux-arc a64linux-gb10;do
  base=$target
  case "$target" in
    a64linux) base=a64linux-generic ;;
    a64linux-grace|a64linux-gb10) base=a64linux ;;
    x86linux-arc) base=x86linux ;;
  esac
  name=open-intelligence-$target
  out=$scratch/$name
  mkdir "$out" "$out/model"
  # Copy named files only. Exclude profiles, prompts, proof logs and build tools.
  cp LICENSE LICENSE-TINYLLAMAS NOTICE model.lock omc.lock "$out/"
  cp docs/FIRST-RUN.md "$out/START.md"
  cp "build/$base/open-intelligence" "$out/open-intelligence"
  for part in layer0 layer1 layer2 layer3 layer4 head;do
    cp "$scratch/model/$part.safetensors" "$out/model/"
  done
  cp "$scratch/model/tok512.bin" "$out/model/"
  case "$target" in
    x86linux-arc)
      cp build/x86linux-opencl/open-intelligence "$out/open-intelligence-opencl"
      for chip in intel-xe2-spv amd-rdna4;do
        timeout -k 3 10 "$cpu" tile "$chip" program >"$out/$chip.spv"
        timeout -k 3 10 "$cpu" tile "$chip" certificate >"$out/$chip.om3c"
        timeout -k 3 12 spirv-val --target-env opencl2.2 "$out/$chip.spv"
        test "$(wc -c <"$out/$chip.om3c")" = 96
      done ;;
    a64linux-gb10) cp build/a64linux-gb10/open-intelligence "$out/open-intelligence-gb10" ;;
  esac
  printf 'kit %s\nsource-manifest-sha256 %s\n' "$target" "$digest" >"$out/BUILD.txt"
  (cd "$out"
    find . -type f -print |sort >../files
    xargs -d '\n' sha256sum <../files >CHECKSUMS.txt
    sha256sum --quiet -c CHECKSUMS.txt
    chmod 755 . model open-intelligence*
    chmod 644 BUILD.txt START.md LICENSE* NOTICE *.lock model/* CHECKSUMS.txt
    if test "$target" = x86linux-arc;then chmod 644 *.om3c *.spv;fi
  )
  tar -C "$scratch" --format=ustar --sort=name --owner=0 --group=0 --numeric-owner --mtime=@0 -cf "$scratch/payload.tar" "$name"
  gzip -9n -c "$scratch/payload.tar" >"$scratch/assets/$name.tar.gz"
done
(cd "$scratch/assets"
  sha256sum *.tar.gz >SHA256SUMS.txt
  sha256sum -c SHA256SUMS.txt
)
mv -T --no-clobber "$scratch/assets" "$dest"
test ! -d "$scratch/assets"

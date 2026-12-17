#!/bin/sh
# Explicit host download. Omega computes the ranges and verifies every final part.
# No invoked build, test, worker or Studio process ever fetches a model implicitly.
set -eu
umask 077
lock=$(dirname "$0")/../model.lock
part=${1:?source DIRECTORY or part DIRECTORY EXECUTABLE}
dest=${2:?destination directory}
pin=$(sed -n 's/^tinyllamas //p' "$lock")
printf '%s\n' "$pin" | grep -Eq '^[a-f0-9]{40}$' || exit 61
url="https://huggingface.co/karpathy/tinyllamas/resolve/$pin/stories260K"
fetch() {
  curl -q --proto '=https' --proto-redir '=https' --retry 1 --retry-delay 1 \
    --connect-timeout 5 --max-time 24 -fsSL "$@"
}
case "$part" in
  source) test "$#" = 2 || exit 64 ;;
  0|1|2|3|4|head|tok) test "$#" = 3 && test -x "$3" || exit 64 ;;
  *) exit 64 ;;
esac
mkdir -p "$dest"
scratch=$(mktemp -d "$dest/.transfer.XXXXXXXX")
trap 'rm -r "$scratch"' EXIT
case "$part" in
  source)
    for file in stories260K.bin tok512.bin;do
      if test -e "$dest/$file" || test -L "$dest/$file";then exit 73;fi
      fetch --max-filesize 1056540 -o "$scratch/$file" "$url/$file"
      sha=$(awk -v key="$file" '$1==key {print $2}' "$lock")
      (cd "$scratch" && printf '%s  %s\n' "$sha" "$file" |shasum -a 256 -c -)
    done
    for file in stories260K.bin tok512.bin;do
      ln "$scratch/$file" "$dest/$file"
    done ;;
  tok)
    fetch --max-filesize 6227 -o "$scratch/vocab" "$url/tok512.bin"
    "$3" stories install "$dest" tok <"$scratch/vocab" ;;
  *)
    "$3" stories ranges "$part" >"$scratch/regions"
    while read -r span;do
      case "$span" in *[!0-9-]*|'') exit 61 ;; esac
      fetch --max-filesize 131072 --range "$span" -D "$scratch/headers" \
        -o "$scratch/part" "$url/stories260K.bin"
      tr -d '\r' <"$scratch/headers" |grep -ix "content-range: bytes $span/1056540"
      cat "$scratch/part" >>"$scratch/payload"
    done <"$scratch/regions"
    "$3" stories from-ranges "$dest" "$part" <"$scratch/payload" ;;
esac

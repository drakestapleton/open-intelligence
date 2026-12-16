#!/bin/sh
# Host-only assembly. Join declarations before functions, preserving module order in each.
set -eu
cd "$(dirname "$0")/.."
case "$1" in
  a64macos|x86linux) printf 'target %s\n' "$1" ;;
  a64linux) ;;
  *) exit 64 ;;
esac
shift
printf 'om2\n'
for unit in "$@"; do
  sed '/^fn /,$d' "$unit"
  printf '\n'
done
for unit in "$@"; do
  sed -n '/^fn /,$p' "$unit"
  printf '\n'
done

#!/bin/sh
# Build only. The extension is pure seeded Omega. Pin the parent, patched
# source, compiler result and self-rebuild before any product compilation.
set -eu
cd "$(dirname "$0")/.."
base=$1
d=$2
digest() { shasum -a 256 "$1" | cut -d' ' -f1; }
pin() { sed -n "s/^$1 //p" omc.lock; }
test "$(digest "$base")" = "$(pin omc-sha256)" || exit 3
parent=compiler/vendor/seed/omc/omc.om
test "$(digest "$parent")" = "$(pin compact-parent-sha256)" || exit 3
patch -s -f -F 0 -o "$d/backend.om" "$parent" <compiler/x86-call.patch
test "$(digest "$d/backend.om")" = "$(pin compact-source-sha256)" || exit 3
timeout -k 5 45 "$base" <"$d/backend.om" >"$d/compact"
test "$(digest "$d/compact")" = "$(pin compact-sha256)" || exit 3
chmod 755 "$d/compact"
timeout -k 5 45 "$d/compact" <"$d/backend.om" >"$d/rebuild"
cmp "$d/rebuild" "$d/compact"
rm "$d/rebuild" "$d/backend.om"
printf 'x86 call emitter %s\n' "$(digest "$d/compact")"

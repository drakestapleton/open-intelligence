#!/bin/sh
# Also inspect the exact ordered source list in smaller assemblies. The
# pinned scanner reports at most 256 functions in a single invocation.
set -eu
cd "$(dirname "$0")/.."
out=$1
shift
check_group() {
  scripts/assemble.sh a64linux "$@" > "$out/subset.om"
  count=$(grep -c '^fn ' "$out/subset.om")
  timeout -k 5 24 omega-inspector scan "$out/subset.om" --strict --json >"$out/subset.json" || {
    cat "$out/subset.json" >&2
    exit 61
  }
  grep -Fq '"verdict":"CLEAN"' "$out/subset.json"
  grep -Fq "\"functions\":$count," "$out/subset.json"
  printf 'omega-inspector strict checked %s functions\n' "$count"
}
# Keep paths as distinct quoted arguments, including an absolute OUT_DIR.
group=
for unit do
  n=$(grep -c '^fn ' "$unit" || true)
  test "$n" -le 256 || { echo "split $unit before inspection" >&2; exit 61; }
  if [ -n "$group" ] && [ "$((used+n))" -gt 232 ]; then
    check_group "$@"
    group=
  fi
  if [ -z "$group" ]; then set --; used=0; group=1; fi
  set -- "$@" "$unit"
  used=$((used+n))
done
if [ -n "$group" ]; then check_group "$@"; fi
rm "$out/subset.om" "$out/subset.json"

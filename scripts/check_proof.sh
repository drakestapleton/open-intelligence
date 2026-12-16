#!/bin/sh
# Run in a fresh directory on a host with the native Evidentia binaries.
set -eu
ev=${EV:-"$HOME/workspace/omega-evidentia/build"}
out=$1
stem=${2:-pool}
mkdir "$out"
shasum -a 256 "$ev/evidentia_frontend" "$ev/evidentia_kernel" "proofs/$stem.espec" "proofs/$stem-broken.espec"
for s in "$stem" "$stem-broken"; do
  timeout -k 10 60 env PATH=/usr/bin:/bin "$ev/evidentia_frontend" emit "proofs/$s.espec" "$out/$s.omev" "$out/$s.lean"
  rc=0
  timeout -k 10 60 env PATH=/usr/bin:/bin "$ev/evidentia_kernel" --verify "$out/$s.omev" --emit-manifest "$out/$s.tsv" || rc=$?
  if [ "$s" = "$stem" ]; then
    test "$rc" = 0
    cat "$out/$s.tsv"
    awk -F '\t' '
      NR==1 { if ($3!="thm_id" || $4!="used_axioms" || $6!="result") exit 1; next }
      NF!=6 || $3=="" || seen[$3]++ || $4!="NONE" || $6!="PASS" { exit 1 }
      END { if (NR<2) exit 1 }
    ' "$out/$s.tsv"
  else
    test "$rc" = 76
    printf 'Evidentia rejected %s rc=%s\n' "$s" "$rc"
  fi
  shasum -a 256 "$out/$s.omev"
done

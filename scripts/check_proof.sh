#!/bin/sh
# Retained M1 native OMEV01 bytes. Do not invoke the legacy frontend,
# regenerate proof source or replace the archived graphs.
set -eu
cd "$(dirname "$0")/.."
kernel=${HISTORICAL_EV:-"$HOME/workspace/omega-evidentia/build/evidentia_kernel"}
out=${1:?fresh results directory}
test "${2:-pool}" = pool || exit 64
mkdir "$out"
printf '%s  %s\n' \
  0e664d3d3f6fd46e84827787ae446e7ca0c2f436aebf121c8f967574a6057cc8 "$kernel" \
  18c69c73a1f82c18665dcf0e820f24a1b640639bfcfc71079e39ce45d15c1d59 proofs/history/pool.omev \
  b304780870237111ec80552a46856b3ce3d4c97595d22be7fcde732ba4c1dcb4 proofs/history/pool-broken.omev | shasum -a 256 -c -
timeout -k 6 33 "$kernel" --verify proofs/history/pool.omev --emit-manifest "$out/pool.tsv"
cat "$out/pool.tsv"
awk -F '\t' '
  NR==1 { if ($3!="thm_id" || $4!="used_axioms" || $6!="result") exit 1; next }
  NF!=6 || seen[$3]++ || $4!="NONE" || $6!="PASS" { exit 1 }
  END { if (NR!=3 || !seen["two_epoch_steps"] || !seen["safe_signing_length"]) exit 1 }
' "$out/pool.tsv"
rc=0
timeout -k 6 33 "$kernel" --verify proofs/history/pool-broken.omev >"$out/negative" 2>&1 || rc=$?
test "$rc" = 76
echo 'PASS M1 archived native bytes and false control rc=76'

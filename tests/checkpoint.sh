#!/bin/sh
# With BAZINGA set, exercise the real CLI and its published **test** OMRC.
# The fixture only tests the storage transport. It never certifies inference.
set -eu
case "$1" in /*) bin=$1 ;; *) bin="$PWD/$1" ;; esac
run() { timeout -k 4 24 ${OI_EMULATOR:+"$OI_EMULATOR"} "$bin" "$@"; }
refuse() {
  want=$1; shift
  rc=0; "$@" >refused.out 2>refused.err || rc=$?
  if [ "$rc" != "$want" ]; then
    cat refused.err >&2
    echo "expected $want got $rc" >&2
    exit 1
  fi
}
umask 077
d=$(mktemp -d "${TMPDIR:-/tmp}/oi-seal.XXXXXXXX")
trap 'rm -rf "$d"' EXIT
cd "$d"
run create pool >state
u=$(run identity user)
run enroll pool "$u" 1 >head
run invite pool "$u" >invitation
run join user <invitation >member
run create other >state2
run pool-seal pool >checkpoint
test "$(wc -c <checkpoint | tr -d ' ')" = 104
run verify-seal user <checkpoint
refuse 65 run pool-seal user
refuse 61 run verify-seal other <checkpoint
head -c 103 checkpoint >short
refuse 61 run verify-seal user <short
cat checkpoint checkpoint >long
refuse 61 run verify-seal user <long
cp checkpoint changed
printf '\001' | dd of=changed bs=1 seek=0 count=1 conv=notrunc 2>/dev/null
refuse 61 run verify-seal user <changed
if [ -n "${BAZINGA:-}" ]; then
  test -x "$BAZINGA/bin/zinga"
  fixture="$BAZINGA/tests/fixtures/sample.omrc"
  echo "8409792edaf99e00fb5093e8d414143d2ebd84de03648e9b1c8ed4455483dde8  $fixture" | shasum -a 256 -c -
  z() { timeout -k 5 18 "$BAZINGA/bin/zinga" "$@"; }
  for k in hot cold author; do z keygen "$k.seed" "$k.pub" >keygen; done
  z init log hot.seed cold.pub >genesis
  cp -R log replica
  refuse 31 z grant log author.pub author.seed
  z grant log author.pub hot.seed
  z admit log checkpoint "$fixture" 42000 938 128 author.seed
  z verify log >verified
  grep -q 'records=3 promotes=1 refusals=0 active_grants=1' verified
  port=${OI_BAZINGA_PORT:-18865}
  z serve-udp log "$port" 4 >sync.log 2>&1 &
  server=$!
  sleep 0.35
  z sync-udp replica 127.0.0.1 "$port" >pull
  grep -q 'ZINGA_SYNC_PULLED records=3' pull
  z sync-udp replica 127.0.0.1 "$port" >second
  grep -q 'ZINGA_SYNC_UPTODATE records=3' second
  wait "$server"
  z verify replica >copy
  cmp copy verified
  cmp log/zinga.seg replica/zinga.seg
  cmp log/frontier.sha256 replica/frontier.sha256
  hash=$(shasum -a 256 checkpoint | cut -d ' ' -f 1)
  cmp checkpoint "replica/blobs/$hash"
  run verify-seal user <"replica/blobs/$hash"
  z revoke log author.pub cold.seed
  refuse 31 z admit log checkpoint "$fixture" 42000 938 128 author.seed
  z verify log >removed
  grep -q 'active_grants=0' removed
  z grant replica cold.pub hot.seed >other-grant
  cp replica/zinga.seg saved
  z serve-udp log "$port" 1 >diverge.log 2>&1 &
  server=$!
  sleep 0.35
  refuse 52 z sync-udp replica 127.0.0.1 "$port"
  wait "$server"
  cmp replica/zinga.seg saved
  z verify replica >different
  cp changed "replica/blobs/$hash"
  refuse 25 z verify replica
  echo 'Bazinga fixture PASS signed prefix, replica, no-op, divergent history, revocation and corrupt blob'
fi
run policy pool 44 >advanced
refuse 74 run verify-seal pool <checkpoint
run pool-seal pool >later
refuse 74 run verify-seal user <later
run export pool >current
run apply user <current >accepted
run verify-seal user <later
refuse 74 run verify-seal user <checkpoint
echo 'Checkpoint PASS forged, truncated, trailing, other pool, stale and future seals refused'

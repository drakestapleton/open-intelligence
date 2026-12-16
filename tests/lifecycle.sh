#!/bin/sh
# Black-box driver only. Each call launches the shipped binary with a fresh process.
set -eu
bin=$1
shift
case "$bin" in /*) ;; *) bin="$PWD/$bin" ;; esac
run() { timeout -k 10 60 ${OI_EMULATOR:+"$OI_EMULATOR"} "$bin" "$@"; }
expect_status() {
  want=$1
  shift
  rc=0
  run "$@" >stdout 2>stderr || rc=$?
  if [ "$rc" != "$want" ]; then
    echo "expected $want for $1, observed $rc" >&2
    exit 1
  fi
}
umask 077
scratch=$(mktemp -d "${TMPDIR:-/tmp}/oi-lifecycle.XXXXXXXX")
trap 'rm -rf "$scratch"' EXIT
cd "$scratch"
run create house >created
grep -q 'epoch=1 policy=36 members=0' created
expect_status 74 create house
a=$(run identity a)
b=$(run identity b)
c=$(run identity c)
test "$a" != "$b" && test "$a" != "$c" && test "$b" != "$c"
run enroll house "$a" 3 "$b" 1 "$c" 2 >enrolled
grep -q 'epoch=2 policy=36 members=3 coadmins=1 revoked=0' enrolled
run export house >epoch2
run invite house "$b" >wrong
expect_status 61 join a <wrong
for p in a b c; do
  pk=$(run key "$p")
  run invite house "$pk" >uri
  grep -q '^oi-pool://' uri
  run join "$p" <uri >join
  grep -q '^local=active$' join
  expect_status 74 join "$p" <uri
done
expect_status 61 revoke c "$b"
expect_status 61 policy a 44
run revoke a "$b" >revoked
grep -q 'epoch=3 policy=36 members=2 coadmins=1 revoked=1' revoked
run export a >epoch3
for p in house b c; do run apply "$p" <epoch3 >applied; done
expect_status 65 show b
grep -q '^local=revoked$' stdout
for p in house a c; do
  run show "$p" >active
  grep -q '^local=active$' active
  run export "$p" >readback
  cmp epoch3 readback
done
expect_status 61 enroll house "$b" 1
expect_status 74 apply c <epoch2
expect_status 74 apply c <epoch3
expect_status 61 apply c </dev/null
printf 'Clouds' >prompt
expect_status 65 public-check house --opt-in --consent <prompt
run policy house 44 >changed
grep -q 'epoch=4 policy=44' changed
expect_status 65 public-check house --opt-in <prompt
expect_status 0 public-check house --opt-in --consent <prompt
cmp prompt stdout
for s in /Users/name/.ssh/id_ed25519 sk-... '%252fUsers%252fname%252fnotes'; do
  printf '%s' "$s" >prompt
  expect_status 65 public-check house --opt-in --consent <prompt
  grep -qxF '[withheld]' stdout
  if grep -qF "$s" stdout stderr; then exit 1; fi
done
printf 'bad' >c.3.ompl
expect_status 61 show c
printf 'M1 CLI PASS joined=3 active=2 revoked=1 co-admin=1 rollback=74 revoked=65 public=opt-in torn=61\n'

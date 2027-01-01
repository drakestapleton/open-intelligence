#!/bin/sh
# SPDX-License-Identifier: MIT
# Knowledge sharing between two profiles on this computer, over loopback UDP.
# All text is synthetic. Usage: sh tests/share.sh PATH/open-intelligence
set -eu
case "$1" in /*) bin=$1 ;; *) bin="$PWD/$1" ;; esac
run() { timeout -k 4 30 ${OI_EMULATOR:+"$OI_EMULATOR"} "$bin" "$@"; }
PORT=${OI_SHARE_PORT:-18791}
at=127.0.0.1:$PORT
umask 077
work=$(mktemp -d "${TMPDIR:-/tmp}/oi-share.XXXXXXXX")
server=
trap 'status=$?; [ -z "$server" ] || kill "$server" 2>/dev/null || true; [ "$status" = 0 ] || tail -n 20 "$work"/last "$work"/serve.log >&2 || true; rm -rf "$work"; exit "$status"' EXIT
cd "$work"
checks=0
# expect CODE TEXT COMMAND...: the exit status and a line of output must both match
expect() {
  code=$1; text=$2; shift 2; rc=0
  run "$@" >last 2>&1 </dev/null || rc=$?
  checks=$((checks + 1))
  { [ "$rc" = "$code" ] && grep -qF -- "$text" last; } || { echo "FAIL $checks: $* (exit $rc, wanted $code and: $text)" >&2; exit 1; }
}
# feed INPUT CODE TEXT COMMAND...
feed() {
  input=$1; code=$2; text=$3; shift 3; rc=0
  printf '%s\n' "$input" | run "$@" >last 2>&1 || rc=$?
  checks=$((checks + 1))
  { [ "$rc" = "$code" ] && grep -qF -- "$text" last; } || { echo "FAIL $checks: $* (exit $rc, wanted $code and: $text)" >&2; exit 1; }
}
id_of() { sed -n 's/^id: //p' last | head -n 1; }

run create family >/dev/null
run identity laptop >/dev/null
run identity stranger >/dev/null
owner=$(run key family)
reader=$(run key laptop)
run enroll family "$reader" 0 >/dev/null
run invite family "$reader" >invite.txt
run join laptop <invite.txt >/dev/null

feed note 65 'Sharing is off' share add family T
feed yes 65 'for adults' share on family
feed 'I am 18 or older' 0 'Nothing is offered yet' share on family
feed 'I am 18 or older' 0 'Nothing is offered yet' share on laptop
feed 'I am 18 or older' 0 'Nothing is offered yet' share on stranger

feed 'Read the error before you retry a build.' 0 'Saved as a draft' share add family 'Retrying'
one=$(id_of)
entry=$(printf 'id: 7\nspace: home\nkind: rule\ndate: 2026-12-30\nowner: someone\n\nWithdraw an offer before you rewrite it.')
feed "$entry" 0 'Saved as a draft' share add-cortex family 'Cortex rule'
two=$(id_of)
if grep -qE 'owner: someone|space: home' last; then echo 'FAIL: the Cortex header left the draft' >&2; exit 1; fi
checks=$((checks + 1))
feed "$(printf 'id: 8\nspace: home\nkind: contract\n\nterms')" 65 'Contracts and party records stay' share add-cortex family C
feed 'my key sk-proj-abcdefghij1234567890abcdefgh' 65 'Refused' share add family K
feed 'see /home/someone/notes' 65 'Refused' share add family P
feed "$(head -c 400 /dev/zero | tr '\0' 'A')" 65 'Refused' share add family E
printf 'a\000b' | { rc=0; run share add family Bin >last 2>&1 || rc=$?; [ "$rc" = 65 ]; }
checks=$((checks + 1))

# started without the run helper so that $! is timeout, which passes kill on to the server
timeout -k 4 120 ${OI_EMULATOR:+"$OI_EMULATOR"} "$bin" share serve family "$at" >serve.log 2>&1 &
server=$!
n=0
until grep -qs 'Press Ctrl-C' serve.log; do n=$((n + 1)); [ "$n" -lt 500 ]; sleep 0.02; done

expect 0 'Nothing is offered.' share browse laptop "$owner" "$at"
expect 66 'No such item' share get laptop "$owner" "$at" "$one"
expect 0 'Offered.' share offer family "$one"
expect 0 'Offered.' share offer family "$two"
feed 'Read the error before you retry a build.' 0 'already offer' share add family 'Retrying'
feed 'I am 18 or older' 0 'already on' share on family
expect 0 'Retrying' share browse laptop "$owner" "$at"
expect 0 'Saved on this computer' share get laptop "$owner" "$at" "$one"
expect 0 'Saved on this computer' share get laptop "$owner" "$at" "$two"
expect 0 'Withdraw an offer before you rewrite it.' share read laptop "$two"
expect 66 'No such item' share offer laptop "$two"
expect 65 'current members' share browse stranger "$owner" "$at"

expect 0 'Withdrawn.' share withdraw family "$one"
expect 0 'your copy is removed' share browse laptop "$owner" "$at"
expect 66 'No such item' share read laptop "$one"

feed '' 0 'signed report' share report laptop "$two" 'Wrong advice'
report=laptop.sh.report.$two
expect 65 'current members' share browse laptop "$owner" "$at"
rc=0; run share check-report family <"$report" >last 2>&1 || rc=$?
checks=$((checks + 1))
{ [ "$rc" = 0 ] && grep -qF 'reason: Wrong advice' last; } || { echo "FAIL $checks: check-report (exit $rc)" >&2; exit 1; }
size=$(wc -c <"$report")
{ head -c $((size - 1)) "$report"; printf x; } >bad
rc=0; run share check-report family <bad >last 2>&1 || rc=$?
checks=$((checks + 1)); [ "$rc" = 61 ]

feed '' 65 'Refused' share report laptop "$two" 'two
lines'
# a record cut short by a crash is skipped and later choices still count
n=1; while [ -e "family.sh.$n" ]; do n=$((n + 1)); done
printf 'x' >"family.sh.$n"
expect 0 'sharing: on' share list family
expect 0 'Unblocked.' share unblock laptop "$owner"
expect 0 'Blocked.' share block family "$reader"
expect 75 'No answer' share browse laptop "$owner" "$at"
expect 0 'Unblocked.' share unblock family "$reader"
expect 0 'withdrawn' share browse laptop "$owner" "$at"

run revoke family "$reader" >/dev/null
expect 75 'No answer' share browse laptop "$owner" "$at"
expect 0 'Every offer is withdrawn' share off family
expect 0 'sharing: off' share list family
echo "SHARE PASS $checks checks"

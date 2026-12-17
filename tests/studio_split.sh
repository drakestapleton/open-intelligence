#!/bin/sh
# Contract check with a separate worker process. A loopback result is
# independent of the cross-machine receipt and never qualifies a GPU.
set -eu
case "$1" in /*) bin=$1 ;; *) bin="$PWD/$1" ;; esac
umask 077
work=$(mktemp -d "${TMPDIR:-/tmp}/oi-split.XXXXXXXX")
cd "$work"
listen=
peer=
step=profiles
finish() {
  rc=$?
  for pid in "$peer" "$listen"; do
    if test -n "$pid";then
      kill -TERM "$pid" 2>/dev/null || true
      wait "$pid" 2>/dev/null || true
    fi
  done
  if test "$rc" != 0;then
    echo "Studio pipeline failed at $step" >&2
    for log in studio.log stage.log paid.log;do
      if test -f "$log";then tail -8 "$log" >&2;fi
    done
  fi
  rm -rf "$work"
  exit "$rc"
}
trap finish EXIT
run() { timeout -k 4 30 ${OI_EMULATOR:+"$OI_EMULATOR"} "$bin" "$@"; }
wait_for() {
  for attempt in $(seq 1 400);do
    if grep -qs "$1" "$2";then return 0;fi
    sleep 0.02
  done
  exit 1
}
port=${OI_STUDIO_QA_PORT:-18180}
base="http://127.0.0.1:$port"
a=127.0.0.1:${OI_SPLIT_WORKER_PORT:-32881}
b=127.0.0.1:${OI_SPLIT_CLIENT_PORT:-32882}
submit() {
  status=$(curl -sS --noproxy '*' --max-time 15 -D headers -o "$2" -w '%{http_code}' \
    -H "Origin: $base" --data-binary @browser -d "$4" "$base$3")
  if test "$status" != "$1";then echo "Expected $1, received $status" >&2;exit 1;fi
}
run create owner >created
key=$(run identity node)
root=$(run key owner)
run enroll owner "$key" 2 >enrolled
run invite owner "$key" | run join node >joined
run always-ready node
step=login
timeout -k 4 85 ${OI_EMULATOR:+"$OI_EMULATOR"} "$bin" studio owner --port "$port" --headless >access 2>studio.log &
listen=$!
wait_for "Studio is listening on $base" studio.log
sed 's/^/Authorization: Bearer /' access >auth
printf 'access=%s' "$(cat access)" >signin
curl --noproxy '*' -fsS --max-time 10 -H "Origin: $base" --data-binary @signin "$base/session" >main
grep -oE 'name="grant" value="[0-9a-f]{64}"' main|head -1|cut -d'"' -f4 |sed 's/^/grant=/'|tr -d '\n' >browser
test "$(wc -c <browser)" -eq 70
step=route
route="active=owner&epoch=2&key=$key"
submit 400 wrong /route "$route&to=0.0.0.0:32881&bind=$b"
submit 400 self /route "$route&to=$b&bind=$b"
submit 200 active /route "$route&to=$a&bind=$b"
grep -q 'Worker selected' active
step=stale
local_route=$(grep -oE 'name="placement" value="[0-9a-f]{64}"' main |cut -d'"' -f4)
test "${#local_route}" = 64
submit 200 current / 'active=owner'
grep -Fq "Worker <code>$(printf %s "$key" |cut -c1-16)</code>" current
placement=$(grep -oE 'name="placement" value="[0-9a-f]{64}"' current |cut -d'"' -f4)
test "${#placement}" = 64
test "$placement" != "$local_route"
submit 409 stale /chat "active=owner&placement=$local_route&prompt=PrivateSample&length=12"
grep -q 'The route changed in another tab' stale
if grep -q 'PrivateSample' stale || grep -q 'discovery ms=' studio.log;then exit 1;fi
echo 'PASS changed placement refuses the stale tab before peer discovery'
step=api
timeout -k 4 35 ${OI_EMULATOR:+"$OI_EMULATOR"} "$bin" worker node "$root" "$a" "$b" >stage.bin 2>stage.log &
peer=$!
wait_for 'worker ready' stage.log
curl -fsS -N --noproxy '*' --max-time 22 -D headers -H @auth -H 'Content-Type: application/json' \
  -d '{"model":"oi-tiny-1","messages":[{"role":"user","content":"Hello"}],"stream":true,"max_tokens":12}' \
  "$base/v1/chat/completions" >chat
wait "$peer"
peer=
grep -q 'local/0-1 peer/2 local/3' headers
grep -q 'selected worker execution=0' studio.log
grep -q 'completed positions=12' stage.log
grep -Fxq 'data: [DONE]' chat
sed -n 's/^data: {/{/p' chat|jq -sr '[.[] | .choices[0].delta.content // ""] | join("")' >words
grep -Fxq 't9 t13 t18 t13 t24 t9 t13 t24 t9 t13 t24 t9' words
step=placement
timeout -k 4 35 ${OI_EMULATOR:+"$OI_EMULATOR"} "$bin" worker node "$root" "$a" "$b" --simulate intel-xe2-spv >stage2.bin 2>stage2.log &
peer=$!
wait_for 'worker ready' stage2.log
submit 200 view /chat "active=owner&placement=$placement&prompt=Hello&length=12"
wait "$peer"
peer=
grep -q 'local/0-1 peer/2 local/3' headers
grep -q 'Intel Xe2 · simulation' view
grep -q 'action="/pause"' view
grep -q 'action="/pools"' view
grep -q '0 ULP' view
grep -q 'completed positions=12' stage2.log
grep -oE '<span> *t[0-9]+</span>' view|sed -E 's@</?span>@@g;s/^ *//'|awk '{if(NR>1)printf " ";printf "%s",$0}END{printf "\n"}' >observed
cmp words observed
echo 'PASS streamed host worker, simulated Xe2 label and matching 12-token browser run'
step=offline
submit 503 unavailable /chat "active=owner&placement=$placement&prompt=Hello&length=12"
grep -q 'Check the worker' unavailable
if grep -q '0 ULP' unavailable;then exit 1;fi
test "$(grep -c 'verified output positions=12' studio.log)" -eq 2
step=paid
submit 200 meter /toggle 'active=owner&epoch=2&flag=2'
run export owner |run apply node >applied
submit 403 direct /route "active=owner&epoch=3&key=$key&to=$a&bind=$b"
timeout -k 4 32 ${OI_EMULATOR:+"$OI_EMULATOR"} "$bin" offer node "$root" "$a" >offer.bin 2>offer.log &
peer=$!
wait_for 'worker ready' offer.log
run give owner "$key" "$a" 3 --bind "$b" >scores 2>paid.log
wait "$peer"
peer=
run credits owner "$key" |grep -q '^credits=1 verified=1 bad=0 audits=1 quarantined=0 settled=1 pending=0$'
submit 200 ledger /activity 'active=owner'
grep -q '<output class="stat">1</output>' ledger
grep -Fq "<code>$(printf %s "$key" |cut -c1-16)</code>" ledger
grep -Fq '<small>1 verified job · 1 credit · 1 replay</small>' ledger
grep -q '1 of 3 probation runs' ledger
step=torn
mv owner.2.omdn complete
head -c 48 complete >owner.2.omdn
submit 200 incomplete /activity 'active=owner'
grep -q 'Balances are hidden' incomplete
if grep -q '<output' incomplete;then exit 1;fi
mv owner.2.omdn partial
mv complete owner.2.omdn
submit 200 restored /activity 'active=owner'
cmp ledger restored
echo 'PASS offline refusal, paid-route policy, signed credit view, truncated copy refusal and recovery'

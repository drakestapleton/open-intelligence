#!/bin/sh
# Host QA only. All application behavior runs inside the assembled binary.
set -eu
case "$1" in /*) bin=$1 ;; *) bin="$PWD/$1" ;; esac
suite=${2:-studio}
umask 077
dir=$(mktemp -d "${TMPDIR:-/tmp}/oi-studio.XXXXXXXX")
port=${OI_STUDIO_QA_PORT:-18180}
base=http://127.0.0.1:$port
other=18181
if test "$port" = "$other";then other=18180;fi
cd "$dir"
job=
finish() {
  status=$?
  if test -n "$job"; then
    kill -TERM "$job" 2>/dev/null || true
    wait "$job" 2>/dev/null || true
  fi
  if test "$status" != 0; then
    echo "Studio failed at $step" >&2
    tail -8 server.log >&2
  fi
  if test -n "${OI_STUDIO_CAPTURE:-}"; then
    mkdir -p "$OI_STUDIO_CAPTURE"
    for file in *.html *.css *.svg; do
      if test -f "$file"; then
        sed -E 's/(name="grant" value=")[a-f0-9]{64}/\1REDACTED/g' "$file" >"$OI_STUDIO_CAPTURE/$file"
      fi
    done
    if test -f stone.webp;then cp stone.webp "$OI_STUDIO_CAPTURE/";fi
    cp server.log "$OI_STUDIO_CAPTURE/"
  fi
  rm -rf "$dir"
  exit "$status"
}
step=start
trap finish EXIT
run() { timeout -k 3 18 ${OI_EMULATOR:+"$OI_EMULATOR"} "$bin" "$@"; }
request() {
  step=$2
  expected=$1
  dest=$2
  route=$3
  shift 3
  actual=$(curl --noproxy '*' -sS -N --max-time 12 -D headers -w '%{http_code}' -o "$dest" "$@" "$base$route")
  test "$expected" = "$actual" || { echo "wanted $expected, got $actual" >&2;exit 1; }
}
form() { request "$1" "$2" "$3" -H @auth -d "$4"; }
page() { request 200 "$1" "$2" -H "Origin: $base" --data-binary @browser; }
chat() { request "$1" "$2" /v1/chat/completions -H @auth -H 'Content-Type: application/json' -d "$3"; }
set --
if test -n "${OI_STUDIO_QA_PORT:-}";then set -- --port "$port";fi
timeout -k 4 86 ${OI_EMULATOR:+"$OI_EMULATOR"} "$bin" studio "$@" --headless >private 2>server.log &
job=$!
for i in $(seq 1 350); do
  if grep -qs 'Studio is listening' server.log;then break;fi
  sleep 0.02
done
grep -Fq "Studio is listening on $base" server.log
grep -Eq '^[a-f0-9]{64}$' private
sed 's/^/Authorization: Bearer /' private > auth
if test "$suite" = guard;then
  # Only the guard fixture recognizes these profiles as sensor inputs.
  form 200 first /create 'name=battery'
  form 200 floor.html /activity 'active=battery'
  grep -Fq '<dt>Battery</dt><dd>20%</dd>' floor.html
  grep -Fq '>Paused · battery</span>' floor.html
  form 200 hold /pause 'active=battery'
  form 200 manual.html /activity 'active=battery'
  grep -Fq '>Paused by you</span>' manual.html
  form 200 release /resume 'active=battery'
  form 200 still-low.html /activity 'active=battery'
  grep -Fq '>Paused · battery</span>' still-low.html
  test ! -f battery.1.hold
  form 200 second /create 'name=charged'
  form 200 above.html /activity 'active=charged'
  grep -Fq '<dt>Battery</dt><dd>21%</dd>' above.html
  grep -Fq '>Automatic</span>' above.html
  form 200 third /create 'name=desktop'
  form 200 desktop.html /activity 'active=desktop'
  if grep -Fq '<dt>Battery</dt>' desktop.html;then exit 61;fi
  form 200 fourth /create 'name=unavailable'
  form 200 unreadable.html /activity 'active=unavailable'
  grep -Fq '>Check failed</span>' unreadable.html
  if grep -Fq '<dt>Battery</dt>' unreadable.html;then exit 61;fi
  echo 'PASS Activity battery pause at 20, manual precedence, 21, desktop and missing readings'
  exit 0
fi
printf 'access=%s' "$(cat private)" > sign
request 200 sign-in.html /
grep -Fq "<code>127.0.0.1:$port</code>" sign-in.html
grep -q 'type="password"' sign-in.html
grep -iq '^Content-Security-Policy:.*default-src' headers
grep -iq '^Cache-Control: no-store' headers
grep -iq '^Referrer-Policy: same-origin' headers
if grep -Eqi '^(Access-Control-Allow-Origin|Set-Cookie):' headers;then exit 1;fi
request 200 tokens.css /tokens.css
request 200 studio.css /studio.css
request 200 stone.webp /stone.webp
echo 'e23734a30f1c6a949d22f8ff9a5c1c6fdd01561ae4c49258ea956c7ba8550ffd  stone.webp' |shasum -a 256 -c -
request 200 aienos-mark-white.svg /aienos-mark-white.svg
echo '8822c282d62864e57dfa17337288bbfdb0ff5b02be783c70c30a12592d3db0ca  tokens.css' |shasum -a 256 -c -
echo 'df963eff31ad3d729a67813b557925b4f5652aed71ea795cb0d706db2957fd18  aienos-mark-white.svg' |shasum -a 256 -c -
request 400 no-origin /session --data-binary @sign
request 400 opaque /session -H 'Origin: null' --data-binary @sign
request 400 other-origin /session -H 'Origin: https://other.invalid' --data-binary @sign
request 400 other-port /session -H "Origin: http://127.0.0.1:$other" --data-binary @sign
request 400 mismatched / -H "Host: 127.0.0.1:$other"
request 400 bad-host / -H 'Host: other.invalid'
request 403 wrong-access /session -H "Origin: $base" -d access=bad
request 403 no-grant /create -H "Origin: $base" -d name=unwanted
test ! -e unwanted.seed
request 200 chat.html /session -H "Origin: $base" --data-binary @sign
grep -Fq "<code>127.0.0.1:$port</code>" chat.html
grep -q 'Tile pipeline' chat.html
test "$(grep -o '<animateTransform ' chat.html |wc -l)" -eq 16
test "$(grep -o '<animate attributeName="d" ' chat.html |wc -l)" -eq 7
grep -q 'prefers-reduced-motion:reduce' studio.css
grep -q 'Hold the tesseract still' chat.html
grep -q 'Layers 0–1' chat.html
grep -q 'Pause rotation' chat.html
grep -q 'Resume rotation' chat.html
grep -q 'url(/stone.webp)' studio.css
grep -oE 'name="grant" value="[0-9a-f]{64}"' chat.html|head -1|cut -d'"' -f4|tr -d '\n' >grant
grep -Eq '^[0-9a-f]{64}$' grant
if grep -Fq -f private chat.html;then exit 1;fi
printf 'grant=%s' "$(cat grant)" >browser
page new.html /pools
grep -q 'Create a pool' new.html
request 403 locked /v1/models
request 200 models /v1/models -H @auth
jq -e '.object == "list" and .data[0].id == "oi-tiny-1"' models >/dev/null
request 400 invalid /v1/chat/completions -H @auth -d 'content=no'
chat 400 missing '{"model":"oi-tiny-1"}'
chat 400 duplicate '{"model":"oi-tiny-1","messages":[{"role":"user","content":"ok"}],"stream":true,"stream":false}'
chat 400 runaway '{"model":"oi-tiny-1","messages":[{"role":"user","content":"ok"}],"max_tokens":65}'
chat 403 filtered '{"model":"oi-tiny-1","messages":[{"role":"user","content":"\u002e\u0073sh/id_ed25519"}]}'
if grep -q 'id_ed25519' filtered;then exit 1;fi
chat 200 stream '{"model":"oi-tiny-1","messages":[{"role":"user","content":"Hello"}],"stream":true,"stream_options":{"include_usage":true},"max_tokens":12}'
grep -iq '^Content-Type: text/event-stream' headers
grep -q 'local/0-1 local/2 local/3' headers
grep -Fxq 'data: [DONE]' stream
sed -n 's/^data: {/{/p' stream > chunks
jq -se 'length == 15 and ([.[].id]|unique|length)==1 and all(.[]; .object=="chat.completion.chunk" and .model=="oi-tiny-1") and .[0].choices[0].delta.role=="assistant" and .[-2].choices[0].finish_reason=="length" and .[-1].usage.completion_tokens==12' chunks >/dev/null
jq -sr '[.[]|.choices[0].delta.content // ""]|join("")' chunks >words
grep -Fxq 't9 t13 t18 t13 t24 t9 t13 t24 t9 t13 t24 t9' words
chat 200 whole '{"messages":[{"content":"Hello","role":"user"}],"model":"oi-tiny-1","max_completion_tokens":12,"temperature":0}'
jq -r '.choices[0].message.content' whole |cmp words -
placement=$(grep -oE 'name="placement" value="[0-9a-f]{64}"' chat.html |cut -d'"' -f4)
test "${#placement}" = 64
request 409 no-placement /chat -H "Origin: $base" --data-binary @browser -d 'active=&prompt=Hello&length=12'
request 409 repeated /chat -H "Origin: $base" --data-binary @browser -d "active=&placement=$placement&placement=$placement&prompt=Hello&length=12"
request 200 output.html /chat -H "Origin: $base" --data-binary @browser -d "active=&placement=$placement&prompt=Hello&length=12"
grep -q '0 ULP' output.html
grep -q 'aria-label="Studio"' output.html
grep -q 'action="/logout"' output.html
grep -q 'action="/activity"' output.html
grep -q 'value="12" selected>12 tokens' output.html
if grep -Fq -f private output.html;then exit 1;fi
grep -q 'verified output positions=12' server.log
request 200 single.html /chat -H "Origin: $base" --data-binary @browser -d "active=&placement=$placement&prompt=Hello&length=1"
grep -q '1 token · ' single.html
grep -q 'value="1" selected>1 token<' single.html
request 200 longer.html /chat -H "Origin: $base" --data-binary @browser -d "active=&placement=$placement&prompt=Hello&length=32"
grep -q 'value="32" selected>32 tokens<' longer.html
test "$(grep -oE '<option value="[0-9]+" selected>[0-9]+ tokens' longer.html|wc -l)" -eq 1
grep -oE 'name="grant" value="[0-9a-f]{64}"' longer.html |cut -d'"' -f4 |sort -u |tr -d '\n' |cmp grant -
request 403 denied.html /chat -H "Origin: $base" --data-binary @browser -d "active=&placement=$placement&prompt=%2Essh%2Fid_ed25519&length=4"
grep -q 'Nothing was sent to a worker' denied.html
grep -q 'name="prompt"' denied.html
if grep -q 'id_ed25519' denied.html;then exit 1;fi
form 409 moved.html /chat 'active=other&prompt=Hello&length=4'
grep -q 'The active profile changed' moved.html
form 400 long.html /chat 'active=&prompt=Hello&length=65'
grep -q 'up to 512 bytes' long.html
grep '^verified output positions=' server.log |cut -d= -f2 >positions
printf '12\n12\n12\n1\n32\n' |cmp positions -
echo 'PASS real HTTP stream, role, 12 token deltas, usage and terminal record, exact single reply'
form 400 path /create 'name=..%2Fbad'
request 200 owner.html /create -H "Origin: $base" --data-binary @browser -d name=owner
run show owner |grep 'epoch=1 policy=36'
form 409 exists /create 'name=owner'
form 200 held.html /pause 'active=owner'
test -f owner.1.hold
page held-activity.html /activity
grep -Fq '>Paused by you</span>' held-activity.html
form 200 resumed.html /resume 'active=owner'
test ! -e owner.1.hold
form 200 meter.html /toggle 'active=owner&epoch=1&flag=2'
form 409 stale /toggle 'active=owner&epoch=1&flag=4'
form 200 checked.html /toggle 'active=owner&epoch=2&flag=4'
form 200 overflow.html /toggle 'active=owner&epoch=3&flag=8'
form 200 onion.html /toggle 'active=owner&epoch=4&flag=16'
form 403 firewall /toggle 'active=owner&epoch=5&flag=32'
run show owner |grep 'epoch=5 policy=58'
form 200 device.html /identity 'name=node'
node=$(run key node)
form 409 swapped /toggle 'active=owner&epoch=5&flag=4'
form 200 selected.html /select 'name=owner'
form 200 roster.html /enroll "active=owner&epoch=5&key=$node&role=1"
form 200 invite.html /invite "active=owner&epoch=6&key=$node"
grep -oE 'oi-pool://[0-9a-f]+' invite.html >invite
run invite owner "$node"|cmp invite -
form 403 strict /route "active=owner&epoch=6&key=$node&to=127.0.0.1:8851&bind=127.0.0.1:8852"
form 200 pick /select 'name=node'
form 400 fake /join 'active=node&code=oi-pool%3A%2F%2Fbad'
form 200 joined.html /join "active=node&code=$(cat invite)"
run show node |grep '^local=active$'
form 409 replay /join "active=node&code=$(cat invite)"
form 200 back /select 'name=owner'
form 200 revoked.html /revoke "active=owner&epoch=6&key=$node"
run show owner |grep 'epoch=7 policy=58 .*revoked=1'
form 403 refused /invite "active=owner&epoch=7&key=$node"
page activity.html /activity
if grep -Eq 'Paused by you|Sharing allowed' activity.html;then exit 61;fi
grep -q 'Credit meter' activity.html
grep -Fq 'Sharing pauses at 20% battery or less.' activity.html
form 200 activity-light.html /theme 'theme=1&section=2'
grep -q 'Credit meter' activity-light.html
form 200 pools-light.html /theme 'theme=1&section=1'
grep -q 'Create, join or open another pool' pools-light.html
for mode in 1 2 3 0;do
  form 200 "theme-$mode.html" /theme "theme=$mode"
done
grep -q 'data-theme="light"' theme-1.html
grep -q 'data-theme="contrast"' theme-2.html
grep -q 'data-theme="cvd"' theme-3.html
if grep -iE 'https?://|<script|<iframe|@import|<object|<embed|<base|=[[:space:]]*"//|=[[:space:]]*"\w+://' ./*.html ./*.css >/dev/null;then exit 1;fi
if sed -e 's|url(/stone\.webp)||g' -e 's|url(#aura)||g' -e 's|url(#shade)||g' ./*.css ./*.html |grep -i 'url(' >/dev/null;then exit 1;fi
page detached.html /logout
request 403 old /pools -H "Origin: $base" --data-binary @browser
echo 'PASS local assets, origin, grant rotation, privacy, create, four policy flags, invite, join, pause, revocation and signed credit view'

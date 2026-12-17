#!/bin/sh
# Loopback QA using the release executable and one temporary browser grant.
set -eu
case "$1" in /*) app=$1 ;; *) app="$PWD/$1" ;; esac
case "$2" in /*) kit=$2 ;; *) kit="$PWD/$2" ;; esac
umask 077
scratch=$(mktemp -d "${TMPDIR:-/tmp}/oi-story-ui.XXXXXXXX")
cd "$scratch"
pid=
step=setup
finish_story_ui() {
  status=$?
  if test -n "$pid";then
    kill -TERM "$pid" 2>/dev/null || true
    wait "$pid" 2>/dev/null || true
  fi
  if test "$status" != 0;then
    echo "Studio story checks failed at $step" >&2
    if test -f studio.log;then tail -8 studio.log >&2;fi
  fi
  cd /
  rm -r "$scratch"
  exit "$status"
}
trap finish_story_ui EXIT
port=${OI_STORIES_WEB_PORT:-18189}
base="http://127.0.0.1:$port"
request() {
  expect=$1; file=$2; path=$3; shift 3
  code=$(curl -q -sS --noproxy '*' -N --max-time 19 -o "$file" -D headers -w '%{http_code}' "$@" "$base$path")
  if test "$code" != "$expect";then
    echo "Expected $expect on $path, received $code" >&2
    exit 61
  fi
}
ask() {
  request "$1" "$2" /v1/chat/completions -H @auth -H 'Content-Type: application/json' -d "$3"
}
submit() {
  request "$1" "$2" /chat -H "Origin: $base" --data-binary @browser \
    -d "active=&placement=$placement&length=$3" --data-urlencode "prompt@$4"
}
mkdir model
cp "$kit"/*.safetensors "$kit"/tok512.bin model/
timeout -k 4 82 ${OI_EMULATOR:+"$OI_EMULATOR"} "$app" studio --stories model --port "$port" --headless >key 2>studio.log &
pid=$!
for try in $(seq 1 500);do
  if grep -qs 'Studio is listening' studio.log;then break;fi
  sleep .02
done
grep -q 'Studio is listening' studio.log
sed 's/^/Authorization: Bearer /' key >auth
step=api
request 403 private /v1/models
request 200 list /v1/models -H @auth
jq -e '[.data[].id]==["stories260k","oi-tiny-1"]' list >/dev/null
ask 400 invalid '{"model":"stories260K","messages":[{"role":"user","content":"Hello"}]}'
ask 403 blocked '{"model":"stories260k","messages":[{"role":"user","content":"\u002e\u0073sh/id_ed25519"}]}'
ask 200 synthetic '{"model":"oi-tiny-1","messages":[{"role":"user","content":"Hello"}],"max_tokens":4}'
jq -e '.model=="oi-tiny-1" and .usage.completion_tokens==4' synthetic >/dev/null
ask 200 text '{"model":"stories260k","messages":[{"role":"user","content":"Once upon a time"}],"max_tokens":44}'
grep -iq '^X-OI-Pipeline: local/0-1 local/2 local/3-4' headers
if grep -iq '^X-OI-Input-Token:' headers;then exit 61;fi
jq -e '.model=="stories260k" and .usage=={"prompt_tokens":5,"completion_tokens":44,"total_tokens":49} and .choices[0].finish_reason=="length"' text >/dev/null
step=stream
ask 200 stream '{"model":"stories260k","stream":true,"stream_options":{"include_usage":true},"messages":[{"role":"user","content":"Once upon a time"}],"max_completion_tokens":44}'
grep -iq '^Content-Type: text/event-stream' headers
test "$(grep -Fxc 'data: [DONE]' stream)" = 1
sed -n 's/^data: {/{/p' stream >events
jq -se 'length==47 and (map(.id)|unique|length)==1 and all(.model=="stories260k") and .[0].choices[0].delta.role=="assistant" and .[-2].choices[0].finish_reason=="length" and .[-1].usage.total_tokens==49' events >/dev/null
jq -sj 'map(.choices[0].delta.content // "")|join("")' events >joined
jq -j '.choices[0].message.content' text >plain
cmp plain joined
printf 'Once upon a time' >prompt
cat prompt plain >complete
printf '\n' >>complete
echo 'c1a365a05bd7fe44afbcb2e5047405b113bfdc9b76214fe2afaedc7353604592  complete' |shasum -a 256 -c -
step=browser
printf 'access=%s' "$(cat key)" >sign
request 200 home /session -H "Origin: $base" --data-binary @sign
grep -oE 'name="grant" value="[0-9a-f]{64}"' home |head -1|cut -d'"' -f4|sed 's/^/grant=/'|tr -d '\n' >browser
test "$(wc -c <browser)" -eq 70
placement=$(grep -oE 'name="placement" value="[0-9a-f]{64}"' home |cut -d'"' -f4)
test "${#placement}" = 64
grep -q 'All five layers' home
submit 200 story 44 prompt
grep -Fq '<em>Once upon a time</em>, there was a little girl named Lily.' story
grep -q 'Layers 3–4' story
grep -q 'Continue</button>' story
if grep -q '0 ULP' story || grep -Fq -f key story;then exit 61;fi
grep -oE 'name="prompt" value="[^"]+"' story|cut -d'"' -f4 >follow
cmp follow complete
printf %s "$(cat follow)" >next
submit 200 continued 44 next
grep -Fq 'She wanted to</em>' continued
printf 'Lily said "<i>" & left.' >quoted
submit 200 escaped 8 quoted
grep -Fq '&quot;&lt;i&gt;&quot; &amp; left.' escaped
if grep -Fq '"<i>"' escaped;then exit 61;fi
step=continuation
# Browser form serialization turns a line break in a hidden value into CRLF.
printf 'Lily\r\nran.' >two_lines
submit 200 normalized 1 two_lines
tr '\n' '|' <normalized | grep -Fq '<em>Lily|ran.</em>'
if grep -q "$(printf '\r')" normalized;then exit 61;fi
printf 'Lily\rran.' >bare_cr
submit 400 malformed 1 bare_cr
printf '%0513d' 1 >oversize
submit 400 too_big 1 oversize
step=integrity
printf '\001' |dd of=model/layer2.safetensors bs=1 seek=0 conv=notrunc 2>/dev/null
ask 503 corrupt '{"model":"stories260k","stream":true,"messages":[{"role":"user","content":"Once upon a time"}]}'
if grep -q 'data: ' corrupt;then exit 61;fi
mv model/layer2.safetensors failed
submit 503 missing 4 prompt
grep -q 'Select its worker in Pools' missing
grep -Fq 'Layer 2</span><strong>Unassigned</strong>' missing
if grep -q 'All five layers' missing;then exit 61;fi
step=placement
mv model/head.safetensors saved
submit 503 absent 4 prompt
grep -q 'Check the model files' absent
if grep -q 'Select its worker\|Layer placement\|All five layers' absent;then exit 61;fi
mv saved model/head.safetensors
cp "$kit"/layer2.safetensors model/
request 200 back / -H "Origin: $base" --data-binary @browser -d 'active='
grep -q 'All five layers' back
if grep -q Unassigned back;then exit 61;fi
submit 200 restored 4 prompt
grep -q 'Llama 2' restored
echo 'PASS story text, streaming, exact counts, synthetic API, escaping, local continuation, stale weights, placement refresh and recovery'

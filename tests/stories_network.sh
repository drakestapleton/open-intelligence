#!/bin/sh
# Host-only, one-use private profiles. No public endpoint or hardware override.
set -eu
case "$1" in /*) app=$1 ;; *) app="$PWD/$1" ;; esac
case "$2" in /*) kit=$2 ;; *) kit="$PWD/$2" ;; esac
group=$3
test -x "$app"
worker=$(dirname "$app")/guard-fixture
inspect=$(dirname "$app")/stories_capture
test -x "$worker"
umask 077
work=$(mktemp -d "${TMPDIR:-/tmp}/oi-story-net.XXXXXXXX")
cd "$work"
pids=
cleanup_story_net() {
  result=$?
  for id in $pids;do
    kill -TERM "$id" 2>/dev/null || true
    wait "$id" 2>/dev/null || true
  done
  if test "$result" != 0;then
    for f in ./*.log;do if test -f "$f";then echo "$f" >&2;tail -10 "$f" >&2;fi;done
  fi
  cd /
  rm -r "$work"
  exit "$result"
}
trap cleanup_story_net EXIT
invoke() { timeout -k 4 42 ${OI_EMULATOR:+"$OI_EMULATOR"} "$app" "$@"; }
start_endpoint() {
  label=$1;shift
  timeout -k 4 62 ${OI_EMULATOR:+"$OI_EMULATOR"} "$@" >"$label.bin" 2>"$label.log" &
  job=$!
  pids="$pids $job"
}
await_line() {
  for attempt in $(seq 1 500);do
    if grep -qs "$2" "$1.log";then return 0;fi
    sleep .02
  done
  exit 1
}
exit_is() {
  want=$1;shift
  rc=0
  "$@" >refused 2>refused.log || rc=$?
  if test "$rc" != "$want" || test -s refused;then
    echo "Expected rejection $want, got $rc" >&2
    exit 1
  fi
}
stage() {
  label=$1;shift
  start_endpoint "$label" "$worker" stories worker "$@"
  await_line "$label" ready
}
mesh() {
  label=$1;shift
  invoke stories mesh "$@" <prompt >"$label.f32" 2>"$label.log"
  cmp "$label.f32" reference
}
base=127.0.0.1:${OI_STORIES_PORT_PREFIX:-3391}
client=${base}1
mid=${base}2
second=${base}3
last=${base}4
entry=${base}5
exit_ep=${base}6
client2=${base}7
client3=${base}8
invoke create owner >owner
owner=$(invoke key owner)
a=$(invoke identity alpha)
b=$(invoke identity beta)
c=$(invoke identity gamma)
fourth=heavy
if test "$group" = mixed;then fourth=delta;fi
d=$(invoke identity "$fourth")
e=$(invoke identity wrong)
hub=$(invoke identity hub)
invoke enroll owner "$a" 2 "$b" 2 "$c" 2 "$d" 2 "$e" 2 >members
if test "$group" = private;then invoke policy owner 52 >policy;fi
for profile in alpha beta gamma "$fourth" wrong;do
  invoke invite owner "$(invoke key "$profile")" >grant
  invoke join "$profile" <grant >joined
  invoke always-ready "$profile"
done
mkdir client layer2
cp "$kit"/head.safetensors "$kit"/tok512.bin client/
for id in 0 1 3 4;do cp "$kit/layer$id.safetensors" client/;done
cp "$kit/layer2.safetensors" layer2/
test ! -e client/layer2.safetensors
printf 'Once upon a time' >prompt
invoke stories run "$kit" 8 --scores --reference <prompt >reference 2>reference.log
test "$(wc -c <reference)" -eq 16384
case "$group" in
  mixed)
    # Each real network process can see one layer in its own model folder.
    # QEMU on one CPU cannot evaluate an entire GPU interpreter inside the
    # network deadline. Keep that deadline and test GPU programs in 6-tiles.
    run_layer() {
      label=$1;lo=$2;hi=$3;dest=$4;source_ep=$5;chip=$6
      mkdir "part$lo"
      cp "$kit/layer$lo.safetensors" "part$lo/"
      set --
      if test -z "$OI_TEST_QEMU";then set -- --simulate "$chip";fi
      stage "$label" "part$lo" "$lo" "$hi" "$label" "$owner" "$dest" "$source_ep" "$@"
    }
    OI_TEST_QEMU=${OI_EMULATOR:-}
    run_layer alpha 0 1 "$mid" "$client" amd-rdna4
    run_layer beta 1 2 "$second" "$client2" intel-xe2-spv
    run_layer gamma 2 3 "$last" "$client3" intel-xe2
    run_layer delta 3 4 "$entry" "$exit_ep" sm121
    mesh combined "$kit" 8 owner --scores --audit \
      0 1 "$a" "$mid" "$client" 1 2 "$b" "$second" "$client2" \
      2 3 "$c" "$last" "$client3" 3 4 "$d" "$entry" "$exit_ep"
    for pid in $pids;do wait "$pid";done
    pids=
    grep -q '^remote steps matched local replay=48$' combined.log
    for name in alpha beta gamma delta;do
      grep -q '^completed positions=12$' "$name.log"
      grep -q '^trained projection tiles=6480$' "$name.log"
      if test -z "$OI_TEST_QEMU";then grep -q '^tiles dispatched to compiled program=6480$' "$name.log";fi
    done
    if test -z "$OI_TEST_QEMU";then
      grep '^trained worker profile=' combined.log | cut -d= -f2 >profiles
      printf '3\n4\n5\n6\n' |cmp - profiles
      echo 'PASS four GPU programs in simulation, 48 remote steps replayed, all scores match'
    else
      echo 'PASS four emulated x86 workers, 48 remote steps replayed, all scores match'
    fi
    # A five-layer span takes longer than the tiny probe's reply deadline.
    # Use a faster simulated target when the whole worker runs under QEMU.
    chip=sm121
    if test -n "$OI_TEST_QEMU";then chip=intel-xe2;fi
    printf A >prompt
    invoke stories run "$kit" 1 --scores --reference <prompt >reference 2>scalar.log
    stage wide "$kit" 0 5 alpha "$owner" "$mid" "$client" --simulate "$chip"
    mesh whole "$kit" 1 owner --scores --audit 0 5 "$a" "$mid" "$client"
    wait "$job";pids=
    grep -q '^remote steps matched local replay=3$' whole.log
    grep -q '^tiles dispatched to compiled program=8100$' wide.log
    echo 'PASS full five-layer simulated interval and exact scores' ;;
  split)
    mkdir left right local
    cp "$kit"/layer1.safetensors left/
    cp "$kit"/layer3.safetensors "$kit"/layer4.safetensors right/
    cp "$kit"/head.safetensors "$kit"/tok512.bin "$kit"/layer0.safetensors "$kit"/layer2.safetensors local/
    stage primary left 1 2 heavy "$owner" "$mid" "$client"
    primary=$job
    stage mirror left 1 2 beta "$owner" "$second" "$client2"
    mirror=$job
    stage tail right 3 5 gamma "$owner" "$last" "$client3"
    tailjob=$job
    mesh multi local 8 owner --scores 1 2 "$d" "$mid" "$client" 1 2 "$b" "$second" "$client2" 3 5 "$c" "$last" "$client3"
    rc=0;wait "$primary" || rc=$?
    test "$rc" = 76
    wait "$mirror";wait "$tailjob";pids=
    grep -q 'warm standby promoted at position=4' multi.log
    grep -q 'completed positions=12' mirror.log
    grep -q 'completed positions=12' tail.log
    echo "PASS five trained layers, two remote spans and one warm standby after position 4"
    stage checked layer2 2 3 alpha "$owner" "$mid"
    mesh replay "$kit" 8 owner --scores --audit 2 3 "$a" "$mid" "$client"
    wait "$job";pids=
    grep -q 'remote steps matched local replay=12' replay.log
    stage broken layer2 2 3 wrong "$owner" "$mid"
    exit_is 79 invoke stories mesh "$kit" 8 owner --audit 2 3 "$e" "$mid" "$client" <prompt
    wait "$job";pids=
    grep -q 'completed positions=3' broken.log
    exit_is 64 invoke stories mesh "$kit" 8 owner 1 3 "$a" "$mid" "$client" 2 4 "$c" "$last" "$client2" <prompt
    exit_is 66 invoke stories run client 8 <prompt
    echo 'PASS all remote steps compared, validly sealed 1-bit mutation refused, invalid overlap and missing local slice refused' ;;
  stream)
    studio=http://127.0.0.1:${OI_STORIES_WEB_PORT:-18189}
    start_endpoint session "$app" studio owner --stories client --port "${OI_STORIES_WEB_PORT:-18189}" --headless
    session=$job
    await_line session 'Studio is listening'
    sed 's/^/Authorization: Bearer /' session.bin >auth
    printf 'access=%s' "$(cat session.bin)" >signin
    page() {
      curl -q -fsS --noproxy '*' --max-time 12 -H "Origin: $studio" "$@"
    }
    page --data-binary @signin "$studio/session" >home
    grep -q 'Layer 2 needs a worker' home
    grep -Fq 'Layer 2</span><strong>Unassigned</strong>' home
    grep -oE 'name="grant" value="[0-9a-f]{64}"' home|head -1|cut -d'"' -f4|sed 's/^/grant=/'|tr -d '\n' >browser
    test "$(wc -c <browser)" -eq 70
    attempt() {
      which=$1;id=$2;pub=$3
      page --data-binary @browser -d "active=owner&epoch=2&key=$pub&to=$mid&bind=$client" "$studio/route" >route
      grep -q 'Worker selected' route
      stage "$which" layer2 2 3 "$id" "$owner" "$mid" "$client"
      curl -q -fsS -N --noproxy '*' --max-time 28 -H @auth -H 'Content-Type: application/json' -D "$which.headers" \
        -d '{"model":"stories260k","messages":[{"role":"user","content":"A"}],"stream":true,"max_tokens":8}' \
        "$studio/v1/chat/completions" >"$which.sse"
      grep -iq '^X-OI-Pipeline: local/0-1 peer/2 local/3-4' "$which.headers"
      sed -n 's/^data: {/{/p' "$which.sse" >"$which.jsonl"
      jq -sj 'map(.choices[0].delta.content // "")|join("")' "$which.jsonl" >"$which.out"
    }
    attempt paused heavy "$d"
    rc=0; wait "$job" || rc=$?;test "$rc" = 76
    pids=$session
    if grep -Fq '[DONE]' paused.sse;then exit 61;fi
    jq -se 'length>2 and .[-1].error.code=="interrupted" and all(.choices[0].finish_reason==null)' paused.jsonl >/dev/null
    test -s paused.out
    attempt resumed alpha "$a"
    wait "$job"
    pids=$session
    test "$(grep -Fxc 'data: [DONE]' resumed.sse)" = 1
    jq -se 'all(.error==null) and .[-1].choices[0].finish_reason=="length"' resumed.jsonl >/dev/null
    printf A |invoke stories run "$kit" 8 --reference >full 2>full.log
    printf '\n' >>resumed.out
    cmp full resumed.out
    head -c "$(wc -c <paused.out |tr -d ' ')" full |cmp - paused.out
    echo 'PASS trained stream interruption without DONE, correct prefix and fresh peer recovery' ;;
  routes)
    for mode in direct relay;do
      set -- --capture
      if test "$mode" = relay;then set -- --capture --relay-only;fi
      start_endpoint broker "$app" broker hub "$owner" "$a" "$entry" "$@"
      relay=$job
      await_line broker 'broker ready'
      stage middle layer2 2 3 alpha "$owner" "$mid" --via "$hub" "$entry"
      mesh "$mode" client 8 owner --scores 2 3 "$a" "$entry" "$client" --via "$hub"
      wait "$job";wait "$relay";pids=
      grep -q "rendezvous $mode" "$mode.log"
      if test "$mode" = relay;then
        timeout -k 4 32 ${OI_EMULATOR:+"$OI_EMULATOR"} "$inspect" "$kit" <broker.bin
        exit_is 61 timeout -k 4 32 ${OI_EMULATOR:+"$OI_EMULATOR"} "$inspect" "$kit" negative <broker.bin
      else
        test ! -s broker.bin
      fi
    done
    echo "PASS direct introduction, forced encrypted relay, clear activation control refused" ;;
  private)
    ca=$(invoke onion-card alpha)
    cb=$(invoke onion-card beta)
    cc=$(invoke onion-card gamma)
    co=$(invoke onion-card owner)
    exit_is 65 invoke stories mesh client 8 owner 2 3 "$a" "$mid" "$client" <prompt
    exit_is 65 invoke stories mesh client 8 owner 2 3 "$a" "$entry" "$client" --onion "$cb" "$cb" "$ca" <prompt
    start_endpoint first "$app" onion-hop beta "$entry" "$client" "$owner" "$exit_ep" "$c" 24
    h1=$job
    start_endpoint second "$app" onion-hop gamma "$exit_ep" "$entry" "$b" "$mid" "$a" 24
    h2=$job
    await_line first ready;await_line second ready
    stage private layer2 2 3 alpha "$owner" "$mid" --onion "$exit_ep" "$cc" "$cb" "$co"
    mesh hidden client 8 owner --scores 2 3 "$a" "$entry" "$client" --onion "$cb" "$cc" "$ca"
    wait "$job"
    grep -q 'OMZ1 hybrid channel ready' hidden.log
    grep -q 'OMZ1 hybrid channel ready' private.log
    invoke policy owner 36 >direct
    invoke export owner >epoch
    invoke apply beta <epoch >ack
    invoke apply gamma <epoch >ack
    rc=0;wait "$h1" || rc=$?;test "$rc" = 65
    rc=0;wait "$h2" || rc=$?;test "$rc" = 65
    pids=
    echo 'PASS two-hop OMZ1, exact trained scores, policy downgrade and repeated hop refused, epoch closes both relays' ;;
  *) exit 64 ;;
esac

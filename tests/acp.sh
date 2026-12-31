#!/bin/sh
# The story agent as an editor would run it. JSON and UTF-8 handling has its own
# suite beside the unit in omega-mv (protocol/acp/gate.sh).
set -eu
case "$1" in /*) app=$1 ;; *) app="$PWD/$1" ;; esac
case "$2" in /*) kit=$2 ;; *) kit="$PWD/$2" ;; esac
umask 077
scratch=$(mktemp -d "${TMPDIR:-/tmp}/oi-acp.XXXXXXXX")
trap 'rm -r "$scratch"' EXIT
cd "$scratch"
run() { timeout -k 4 60 ${OI_EMULATOR:+"$OI_EMULATOR"} "$app" "$@"; }
start='{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":1}}
{"jsonrpc":"2.0","id":2,"method":"session/new","params":{"cwd":"/tmp","mcpServers":[]}}'
turn() { printf '{"jsonrpc":"2.0","id":%s,"method":"session/prompt","params":{"sessionId":"s-1","prompt":[{"type":"text","text":"%s"}]}}\n' "$1" "$2"; }
reply() { jq -rj --argjson id "$1" -n '[inputs]|(map(.id==$id)|index(true)) as $e|(.[:$e]|map(.id!=null)|rindex(true)) as $s|.[$s+1:$e][].params.update.content.text' "$2"; }
stop_is() { test "$(jq -r --argjson id "$1" 'select(.id==$id).result.stopReason' "$3")" = "$2" || { echo "Turn $1 did not end with $2" >&2; exit 61; }; }
refuse() { rc=0; run "$@" </dev/null >out 2>err || rc=$?; test "$rc" != 0 && test ! -s out || exit 61; }

long=$(printf '%0513d' 0)
{ printf '%s\n' "$start"; turn 3 'Once upon a time'; turn 4 'Once upon \u0061 time'
  turn 5 "$long"; turn 6 '\u002e\u0073sh/id_ed25519'; turn 7 '\ud83c\udf52 cherry'; turn 8 'The little dog'; } >in
run acp "$kit" 44 <in >out
printf 'Once upon a time' | run stories run "$kit" 44 >story 2>/dev/null
reply 3 out >got; echo >>got; cmp story got
reply 4 out >got; echo >>got; cmp story got
printf 'The little dog' | run stories run "$kit" 44 >story 2>/dev/null
reply 8 out >got; echo >>got; cmp story got
stop_is 3 max_tokens out; stop_is 7 max_tokens out
stop_is 5 refusal out; reply 5 out | grep -q '512 bytes'
stop_is 6 refusal out; reply 6 out | grep -q 'not given to the model'
echo 'PASS editor turns match the terminal, private and long text refused'

# Cancel once the first words have arrived. The model must stop early and answer the next turn.
mkfifo cancel
run acp "$kit" 500 <cancel >part &
job=$!
exec 3>cancel
printf '%s\n' "$start" >&3
turn 3 'Once upon a time' >&3
for i in $(seq 1 1000); do if grep -q agent_message_chunk part; then break; fi; sleep .005; done
printf '%s\n' '{"jsonrpc":"2.0","method":"session/cancel","params":{"sessionId":"s-1"}}' >&3
turn 4 'The little dog' >&3
exec 3>&-
wait "$job"
stop_is 3 cancelled part
test "$(reply 3 part | wc -c)" -lt "$(reply 4 part | wc -c)"
echo 'PASS cancellation stops the model'

refuse acp
refuse acp "$scratch/absent"
refuse acp "$kit" 0
refuse acp "$kit" 513
refuse acp "$kit" 44 extra
echo 'PASS wrong arguments refused'

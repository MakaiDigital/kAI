# shellcheck shell=sh disable=SC2154

[ -n "$KAI_VERIFY_CMDS" ] || exit 0
state=$(kai_state_dir)
[ -f "$state/session-$session.workflow" ] || exit 0

max=3
start_file="$state/session-$session.start"
blocks_file="$state/session-$session.blocks"
blocked_file="$state/session-$session.blocked"
gave_up_file="$state/session-$session.gave-up"
fingerprint=$(kai_fingerprint)
give_up() {
  printf '%s\n' "$fingerprint" >"$gave_up_file"
  jq -n --arg m "kai: $1; stopping anyway. Run 'kai verify' and fix the failures before shipping." '{systemMessage: $m}'
  exit 0
}

if [ ! -f "$start_file" ]; then
  printf '%s\n' "$fingerprint" >"$start_file"
  exit 0
fi
[ "$hook_stop_active" = true ] || rm -f "$blocks_file"
[ "$fingerprint" != "$(cat "$start_file")" ] || exit 0
[ "$fingerprint" != "$(cat "$state/verified" 2>/dev/null)" ] || exit 0
[ "$fingerprint" != "$(cat "$gave_up_file" 2>/dev/null)" ] || exit 0
[ "$fingerprint" != "$(cat "$blocked_file" 2>/dev/null)" ] || give_up "verification failed and no file changed since"
blocks=$(cat "$blocks_file" 2>/dev/null || echo 0)
[ "$blocks" -lt "$max" ] || exit 0

if output=$(KAI_FINGERPRINT=$fingerprint "$KAI_ROOT/bin/kai" verify 2>&1); then
  rm -f "$blocks_file"
  exit 0
fi

blocks=$((blocks + 1))
printf '%s\n' "$blocks" >"$blocks_file"
[ "$blocks" -lt "$max" ] || give_up "verification still failing after $blocks attempts"
printf '%s\n' "$fingerprint" >"$blocked_file"
printf 'kai: verification failed (attempt %s of %s). Fix the failures; do not weaken or edit tests to make them pass. If you have to stop instead, to ask the person something or because a failure is not from this change, say so with the evidence: the checks run again only after a file changes.\n\n%s\n' \
  "$blocks" "$max" "$output" >&2
exit 2

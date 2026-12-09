load helpers

setup() {
  make_repo
  git switch -qc PAY-1-work
}

start_session() {
  write_config jira PAY "$1"
  commit_config
  run_hook session-start >/dev/null
  mark_workflow
}

stop_again() { hook_input "${1:-s1}" | jq -c '.stop_hook_active = true' | "$KAI" hook stop; }

runs() { wc -l <"$(git rev-parse --absolute-git-dir)/runs" | tr -d ' '; }
COUNTING_VERIFY='echo run >>"$(git rev-parse --absolute-git-dir)/runs"'

@test "does nothing in a session that never ran a kai command" {
  write_config jira PAY "$COUNTING_VERIFY"
  commit_config
  run_hook session-start >/dev/null
  echo change >>README.md
  run run_hook stop
  [ "$status" -eq 0 ]
  [ -z "$output" ]
  [ ! -e "$(git rev-parse --absolute-git-dir)/runs" ]
}

@test "a workflow command in another session does not turn the checks on here" {
  start_session "exit 1"
  echo change >>README.md
  run run_hook stop s2
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

@test "nothing changed since the session started: no verify" {
  start_session "exit 1"
  run run_hook stop
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

@test "a session that started before kai records a baseline and lets Claude stop" {
  write_config jira PAY "exit 1"
  mark_workflow
  run run_hook stop
  [ "$status" -eq 0 ]
  [ -f "$(git rev-parse --absolute-git-dir)/kai/session-s1.start" ]
}

@test "blocks finishing while verification fails, then gives up with a warning" {
  start_session 'echo "expected 2 got 3"; exit 1'
  echo change >>README.md
  run run_hook stop
  [ "$status" -eq 2 ]
  [[ "$output" == *"attempt 1 of 3"* ]] || false
  [[ "$output" == *"expected 2 got 3"* ]] || false
  [[ "$output" == *"the checks run again only after a file changes"* ]] || false
  echo fix >>README.md
  run stop_again
  [ "$status" -eq 2 ]
  [[ "$output" == *"attempt 2 of 3"* ]] || false
  echo fix2 >>README.md
  run stop_again
  [ "$status" -eq 0 ]
  [[ "$(echo "$output" | jq -r .systemMessage)" == *"still failing after 3 attempts"* ]] || false
  run run_hook stop
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

@test "a stop with no file changed since a block is let through with a warning, without running the checks again" {
  start_session "$COUNTING_VERIFY; exit 1"
  echo change >>README.md
  run run_hook stop
  [ "$status" -eq 2 ]
  run stop_again
  [ "$status" -eq 0 ]
  [[ "$(echo "$output" | jq -r .systemMessage)" == *"no file changed since"* ]] || false
  [ "$(runs)" -eq 1 ]
  run run_hook stop
  [ "$status" -eq 0 ]
  [ -z "$output" ]
  [ "$(runs)" -eq 1 ]
}

@test "after giving up, a new change gets three attempts of its own" {
  start_session 'exit 1'
  echo change >>README.md
  run_hook stop || true
  echo fix >>README.md
  stop_again || true
  echo fix2 >>README.md
  run stop_again
  [ "$status" -eq 0 ]
  echo another >>README.md
  run run_hook stop
  [ "$status" -eq 2 ]
  [[ "$output" == *"attempt 1 of 3"* ]] || false
}

@test "a new turn starts its attempts again" {
  start_session 'exit 1'
  echo change >>README.md
  run_hook stop || true
  echo fix >>README.md
  run stop_again
  [[ "$output" == *"attempt 2 of 3"* ]] || false
  echo fix2 >>README.md
  run run_hook stop
  [ "$status" -eq 2 ]
  [[ "$output" == *"attempt 1 of 3"* ]] || false
}

@test "a resumed or compacted session still checks the edits made before it" {
  start_session "exit 1"
  echo change >>README.md
  run_hook session-start >/dev/null
  run run_hook stop
  [ "$status" -eq 2 ]
}

@test "lets Claude finish when verification passes, and caches the result" {
  start_session "$COUNTING_VERIFY"
  echo change >>README.md
  run run_hook stop
  [ "$status" -eq 0 ]
  run run_hook stop
  [ "$(runs)" -eq 1 ]
}

@test "without jq, each session starts from its own baseline" {
  write_config jira PAY "exit 1"
  commit_config
  bin="$BATS_TEST_TMPDIR/bin"
  mkdir -p "$bin"
  for c in cat cp date dirname find git grep head mkdir mktemp rm sed sh tail tr; do ln -s "$(command -v "$c")" "$bin/$c"; done
  env PATH="$bin" "$KAI" hook session-start </dev/null >/dev/null
  echo change >>README.md
  env PATH="$bin" "$KAI" hook session-start </dev/null >/dev/null
  mkdir -p "$(git rev-parse --absolute-git-dir)/kai" && : >"$(git rev-parse --absolute-git-dir)/kai/session-.workflow"
  run env PATH="$bin" "$KAI" hook stop </dev/null
  [ "$status" -eq 0 ]
}

@test "committing only spec artifacts does not trigger another run" {
  start_session "$COUNTING_VERIFY"
  echo change >>README.md
  run_hook stop
  mkdir -p docs/specs/PAY-1 && echo e >docs/specs/PAY-1/evidence.md
  git add -A && git commit -qm evidence
  run run_hook stop
  [ "$status" -eq 0 ]
  [ "$(runs)" -eq 1 ]
}

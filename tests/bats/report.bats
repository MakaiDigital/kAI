load helpers

setup() {
  DIR="$BATS_TEST_TMPDIR/results"
  mkdir -p "$DIR"
}

record() {
  printf '%s\n' "$1" >>"$DIR/gates"
  printf '%s\n' "$2" >"$DIR/$1.status"
  printf '%s\n' "$3" >"$DIR/$1.out"
}

@test "report is a command and starts with the sticky comment's marker" {
  record ticket-ref 0 "ticket-ref: PAY-1"
  run "$KAI" report --dir "$DIR" --sha abc123 --run-url https://example.com/run/1
  [ "$status" -eq 0 ]
  [ "${lines[0]}" = "<!-- kai-gates -->" ]
  [ "${lines[1]}" = "## Kai gates" ]
}

@test "all gates passing gives VERDICT: PASS, one row per gate and the commit" {
  record ticket-ref 0 "ticket-ref: PAY-1"
  record definition 0 "definition: low tier, no spec required"
  run "$KAI" report --dir "$DIR" --sha abc123 --run-url https://example.com/run/1
  [[ "$output" == *"VERDICT: PASS"* ]] || false
  [[ "$output" != *"VERDICT: FAIL"* ]] || false
  [[ "$output" == *"| ticket-ref | ✅ pass | ticket-ref: PAY-1 |"* ]] || false
  [[ "$output" == *"| definition | ✅ pass | definition: low tier, no spec required |"* ]] || false
  [[ "$output" == *"Checked commit abc123"* ]] || false
  [[ "$output" == *"[View run](https://example.com/run/1)"* ]] || false
}

@test "a failing gate gives VERDICT: FAIL and its full output" {
  record ticket-ref 0 "ticket-ref: PAY-1"
  record contract 1 "contract: PAY-1 is not proven:
  docs/specs/PAY-1/evidence.md is missing (run /kai:prove)"
  run "$KAI" report --dir "$DIR" --sha abc123 --run-url u
  [[ "$output" == *"VERDICT: FAIL"* ]] || false
  [[ "$output" == *"| contract | ❌ fail | contract: PAY-1 is not proven: |"* ]] || false
  [[ "$output" == *"### contract"* ]] || false
  [[ "$output" == *"docs/specs/PAY-1/evidence.md is missing (run /kai:prove)"* ]] || false
}

@test "passing gates do not get a section of their own" {
  record ticket-ref 0 "ticket-ref: PAY-1"
  run "$KAI" report --dir "$DIR" --sha abc123 --run-url u
  [[ "$output" != *"### ticket-ref"* ]] || false
}

@test "a pipe in a gate's output does not break the table" {
  record verify 1 "FAIL  a | b"
  run "$KAI" report --dir "$DIR" --sha abc123 --run-url u
  [[ "$output" == *"| verify | ❌ fail | FAIL  a \| b |"* ]] || false
}

@test "report mode says the job stays green" {
  record contract 1 "contract: PAY-1 is not proven:"
  echo report >"$DIR/mode"
  run "$KAI" report --dir "$DIR" --sha abc123 --run-url u
  [[ "$output" == *"VERDICT: FAIL"* ]] || false
  [[ "$output" == *"KAI_ENFORCE=report"* ]] || false
}

@test "block mode does not mention report mode" {
  record contract 1 "contract: PAY-1 is not proven:"
  echo block >"$DIR/mode"
  run "$KAI" report --dir "$DIR" --sha abc123 --run-url u
  [[ "$output" != *"KAI_ENFORCE"* ]] || false
}

@test "no results is an error" {
  run "$KAI" report --dir "$DIR" --sha abc123 --run-url u
  [ "$status" -eq 1 ]
  [[ "$output" == *"no gate results"* ]] || false
}

@test "KAI_ENFORCE accepts report and block and rejects anything else" {
  make_repo
  write_config
  for v in report block; do
    echo "KAI_ENFORCE=$v" >>.kai/config
    run "$KAI" gate ticket-ref --branch PAY-1-x
    [ "$status" -eq 0 ]
  done
  echo "KAI_ENFORCE=warn" >>.kai/config
  run "$KAI" gate ticket-ref --branch PAY-1-x
  [ "$status" -eq 1 ]
  [[ "$output" == *"KAI_ENFORCE in .kai/config must be report or block, not 'warn'"* ]] || false
}

@test "an observed gate that fails is shown as would fail, with its output, and does not fail the verdict" {
  record ticket-ref 0 "ticket-ref: PAY-1"
  record verify 1 "FAIL  npm test (exit 1)"
  echo "verify" >"$DIR/observe"
  run "$KAI" report --dir "$DIR" --sha abc123 --run-url u
  [[ "$output" == *"VERDICT: PASS"* ]] || false
  [[ "$output" == *"KAI_OBSERVE: verify would have failed."* ]] || false
  [[ "$output" == *"| verify | 👀 would fail | FAIL  npm test (exit 1) |"* ]] || false
  [[ "$output" == *"### verify"* ]] || false
}

@test "a gate outside KAI_OBSERVE still fails the verdict" {
  record contract 1 "contract: PAY-1 is not proven:"
  record verify 1 "FAIL  npm test (exit 1)"
  echo "verify" >"$DIR/observe"
  run "$KAI" report --dir "$DIR" --sha abc123 --run-url u
  [[ "$output" == *"VERDICT: FAIL"* ]] || false
  [[ "$output" == *"| contract | ❌ fail |"* ]] || false
}

@test "the detail is the gate's own line, not the tier lines or passing commands printed before it" {
  record contract 1 "medium src/app.js
low docs/readme.md
contract: PAY-1 is not proven:"
  record verify 1 "PASS  lint
FAIL  npm test (exit 1)"
  record definition 1 "medium src/app.js
kai: cannot diff against origin/main; in CI, check out with fetch-depth: 0"
  run "$KAI" report --dir "$DIR" --sha abc123 --run-url u
  [[ "$output" == *"| contract | ❌ fail | contract: PAY-1 is not proven: |"* ]] || false
  [[ "$output" == *"| verify | ❌ fail | FAIL  npm test (exit 1) |"* ]] || false
  [[ "$output" == *"| definition | ❌ fail | kai: cannot diff against origin/main; in CI, check out with fetch-depth: 0 |"* ]] || false
}

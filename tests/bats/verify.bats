load helpers

setup() { make_repo; }

@test "passes when every command passes and records the fingerprint" {
  write_config jira PAY "true
echo hello"
  run "$KAI" verify
  [ "$status" -eq 0 ]
  [[ "$output" == *"PASS  true"* ]] || false
  [ -s "$(git rev-parse --absolute-git-dir)/kai/verified" ]
}

@test "runs every command and fails if any fails" {
  write_config jira PAY "echo broken; exit 3
touch ran-second"
  run "$KAI" verify
  [ "$status" -ne 0 ]
  [[ "$output" == *"FAIL  echo broken; exit 3 (exit 3)"* ]] || false
  [[ "$output" == *"broken"* ]] || false
  [ -f ran-second ]
  [ ! -e "$(git rev-parse --absolute-git-dir)/kai/verified" ]
}

@test "writes a Markdown evidence file" {
  write_config jira PAY "echo all good"
  commit_config
  run "$KAI" verify --evidence docs/specs/PAY-1/evidence.md
  [ "$status" -eq 0 ]
  grep -q 'Result: \*\*PASS\*\*' docs/specs/PAY-1/evidence.md
  grep -q "^kai verify on commit $(git rev-parse HEAD) at " docs/specs/PAY-1/evidence.md
  grep -q '^## PASS: echo all good (exit 0)$' docs/specs/PAY-1/evidence.md
  grep -q '^all good$' docs/specs/PAY-1/evidence.md
}

@test "evidence describes a commit, so it refuses uncommitted changes outside docs/specs/" {
  write_config jira PAY "echo all good"
  commit_config
  echo change >>README.md
  run "$KAI" verify --evidence docs/specs/PAY-1/evidence.md
  [ "$status" -eq 1 ]
  [[ "$output" == *"commit your changes first: evidence must describe a commit, and these files differ from it:"* ]] || false
  [[ "$output" == *" M README.md"* ]] || false
  [ ! -e docs/specs/PAY-1/evidence.md ]
  git checkout -q README.md
  echo 'test("new")' >new.test.js
  run "$KAI" verify --evidence docs/specs/PAY-1/evidence.md
  [ "$status" -eq 1 ]
  [[ "$output" == *"?? new.test.js"* ]] || false
  rm new.test.js
  mkdir -p docs/specs/PAY-1 && echo plan >docs/specs/PAY-1/plan.md
  run "$KAI" verify --evidence docs/specs/PAY-1/evidence.md
  [ "$status" -eq 0 ]
}

@test "the evidence keeps a command's full output, the terminal its last 40 lines" {
  write_config jira PAY "seq 1 250; exit 1"
  commit_config
  run "$KAI" verify --evidence docs/specs/PAY-1/evidence.md
  [ "$status" -eq 1 ]
  grep -qx 1 docs/specs/PAY-1/evidence.md
  grep -qx 250 docs/specs/PAY-1/evidence.md
  [ "$(printf '%s\n' "$output" | grep -c '^      [0-9]*$')" -eq 40 ]
  [[ "$output" == *"[last 40 of 250 lines; the full output is in "* ]] || false
  log=$(printf '%s\n' "$output" | sed -n 's/.*the full output is in \(.*\) on the machine that ran this]$/\1/p')
  grep -qx 1 "$log"
}

@test "a short failure shows all of its output and no truncation note" {
  write_config jira PAY "echo short; exit 1"
  run "$KAI" verify
  [[ "$output" == *"short"* ]] || false
  [[ "$output" != *"last 40 of"* ]] || false
}

@test "a relative evidence path is relative to the repository root" {
  write_config jira PAY "echo all good"
  mkdir src && echo x >src/app.js
  commit_config
  cd src
  run "$KAI" verify --evidence docs/specs/PAY-1/evidence.md
  [ "$status" -eq 0 ]
  grep -q '^all good$' "$TEST_REPO/docs/specs/PAY-1/evidence.md"
  [ ! -e "$TEST_REPO/src/docs/specs" ]
}

@test "warns and succeeds when nothing is configured" {
  write_config
  echo "KAI_VERIFY_CMDS=''" >>.kai/config
  run "$KAI" verify
  [ "$status" -eq 0 ]
  [[ "$output" == *"nothing to verify"* ]] || false
}

@test "refuses to write evidence when nothing is configured" {
  write_config
  echo "KAI_VERIFY_CMDS=''" >>.kai/config
  commit_config
  run "$KAI" verify --evidence docs/specs/PAY-1/evidence.md
  [ "$status" -eq 1 ]
  [[ "$output" == *"no evidence to write"* ]] || false
  [ ! -e docs/specs/PAY-1/evidence.md ]
}

@test "the fingerprint ignores changes under docs/specs/" {
  write_config jira PAY true
  "$KAI" verify
  before=$(cat "$(git rev-parse --absolute-git-dir)/kai/verified")
  mkdir -p docs/specs/PAY-1 && echo x >docs/specs/PAY-1/spec.md
  . "$REPO_ROOT/plugins/kai/scripts/lib/common.sh"
  kai_load_config
  [ "$(kai_fingerprint)" = "$before" ]
  echo change >>README.md
  [ "$(kai_fingerprint)" != "$before" ]
}

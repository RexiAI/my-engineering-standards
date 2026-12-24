#!/usr/bin/env bats
# child-repo-gate-defaults.bats — ADR 0037: deterministic gate defaults for
# child repos — principles budget, god-file ratchet, stack-detected test
# command, change-scoped principles gate, and the opencode.json bridge check.
# Fixture: a throwaway Python/FastAPI-shaped child repo with a `.standards`
# path, an `origin/main` ref, and a pre-existing 160-line god file.

load test_helper
bats_require_minimum_version 1.5.0

BUDGET="$REPO_ROOT/scripts/principles-budget.sh"
DEFAULTS="$REPO_ROOT/scripts/spec-gate-defaults.sh"
BRIDGE="$REPO_ROOT/scripts/check-opencode-bridge.sh"
PRINCIPLES="$REPO_ROOT/scripts/check-code-principles.sh"
DRIVER="$REPO_ROOT/scripts/run-spec-build.sh"

py_lines() { # py_lines <file> <n> — n-line python module with 2 defs
  { echo "def a():"; echo "    return 1"; echo "def b():"; echo "    return 2"
    local i; for ((i = 5; i <= $2; i++)); do echo "X$i = $i"; done; } > "$1"
}

setup() {
  setup_tmpdir
  CHILD="$BATS_TEST_TMPDIR/child"
  mkdir -p "$CHILD/app" "$CHILD/tests"
  cd "$CHILD"
  git init -q -b main .
  git config user.email t@example.com; git config user.name t
  printf '[project]\nname = "child"\n' > pyproject.toml
  py_lines app/legacy.py 160
  py_lines app/small.py 20
  git add -A; git commit -qm base
  git update-ref refs/remotes/origin/main HEAD
  git checkout -q -b spec/001-x
}

teardown() {
  cd /; teardown_tmpdir
}

# ── spec-gate-defaults.sh ────────────────────────────────────────────────────
@test "ADR0037-01: test-cmd detects a Python child repo (uv, .venv, python3)" {
  run "$DEFAULTS" test-cmd
  [ "$status" -eq 0 ]
  [[ "$output" == *"pytest"* ]]
  touch uv.lock
  run "$DEFAULTS" test-cmd
  [ "$output" = "uv run pytest" ]
}

@test "ADR0037-02: test-cmd detects node, go, maven, and the standards bats layout" {
  rm pyproject.toml
  echo '{"scripts": {"test": "x"}}' > package.json
  run "$DEFAULTS" test-cmd; [ "$output" = "npm test" ]
  rm package.json; echo 'module x' > go.mod
  run "$DEFAULTS" test-cmd; [ "$output" = "go test ./..." ]
  rm go.mod; echo '<project/>' > pom.xml
  run "$DEFAULTS" test-cmd; [ "$output" = "mvn -q test" ]
  rm pom.xml; mkdir -p scripts/tests; touch scripts/tests/a.bats
  run "$DEFAULTS" test-cmd; [ "$output" = "bats scripts/tests" ]
}

@test "ADR0037-03: test-cmd fails loudly when no stack is detected" {
  rm pyproject.toml
  run --separate-stderr "$DEFAULTS" test-cmd
  [ "$status" -eq 1 ]
  [[ "$stderr" == *"SPEC_TEST_CMD"* ]]
}

@test "ADR0037-04: base-ref is the merge-base with origin's default branch" {
  echo "Y = 1" > app/new.py; git add -A; git commit -qm work
  run "$DEFAULTS" base-ref
  [ "$status" -eq 0 ]
  [ "$output" = "$(git rev-parse origin/main)" ]
}

# ── principles-budget.sh ─────────────────────────────────────────────────────
@test "ADR0037-05: budget lists a pre-existing god file as OVER before any change" {
  run "$BUDGET" origin/main
  [ "$status" -eq 0 ]
  [[ "$output" == *"OVER"*"app/legacy.py"*"160/150"* ]]
  [[ "$output" != *"app/small.py"* ]]
}

@test "ADR0037-06: budget --strict fails when a pre-existing god file grows" {
  echo "Z = 0" >> app/legacy.py
  run "$BUDGET" --strict origin/main
  [ "$status" -eq 1 ]
  [[ "$output" == *"changed: +1 lines"* ]]
  [[ "$output" == *"gate will FAIL"* ]]
}

@test "ADR0037-07: budget --strict passes when a god file shrinks and new code goes to a new module" {
  sed -i '$d' app/legacy.py
  py_lines app/feature.py 40
  run "$BUDGET" --strict origin/main
  [ "$status" -eq 0 ]
  [[ "$output" == *"app/feature.py"*"changed: new file"* ]]
}

# ── check-code-principles.sh -BaseRef ratchet ────────────────────────────────
@test "ADR0037-08: ratchet — grown pre-existing god file FAILs with split guidance" {
  echo "Z = 0" >> app/legacy.py
  run "$PRINCIPLES" -BaseRef origin/main
  [ "$status" -ne 0 ]
  [[ "$output" == *"pre-existing god file grew by 1 lines"* ]]
  [[ "$output" == *"move new code to a new module"* ]]
}

@test "ADR0037-09: ratchet — touched but not grown god file is WARN, not FAIL" {
  sed -i 's/^X10 = 10$/X10 = 11/' app/legacy.py
  run "$PRINCIPLES" -BaseRef origin/main
  [[ "$output" == *"pre-existing god file did not grow"* ]]
  [[ "$output" != *"FAIL"*"app/legacy.py"* ]]
}

@test "ADR0037-10: ratchet — a file newly crossing the threshold still FAILs" {
  py_lines app/small.py 170
  run "$PRINCIPLES" -BaseRef origin/main
  [ "$status" -ne 0 ]
  [[ "$output" == *"SRP: god file (python)"*"app/small.py"* ]]
}

# ── check-opencode-bridge.sh ─────────────────────────────────────────────────
write_agent_file() { mkdir -p .standards/agents; touch ".standards/agents/$1.md"; }

@test "ADR0037-11: bridge check passes for the shipped template" {
  write_agent_file spec-specifier; write_agent_file spec-builder; write_agent_file pr-review
  cp "$REPO_ROOT/templates/opencode.json.bridge" opencode.json
  run "$BRIDGE"
  [ "$status" -eq 0 ]
  [[ "$output" == PASS* ]]
}

@test "ADR0037-12: bridge check fails on retired agents and missing spec-builder, with the fix" {
  write_agent_file spec-specifier
  cat > opencode.json <<'EOF'
{"agent": {"spec-specifier": {"prompt": "{file:.standards/agents/spec-specifier.md}"},
           "spec-pipeline": {"prompt": "{file:.standards/agents/spec-pipeline.md}"}}}
EOF
  run "$BRIDGE"
  [ "$status" -eq 1 ]
  [[ "$output" == *"required agent 'spec-builder' is not defined"* ]]
  [[ "$output" == *"retired agent 'spec-pipeline'"* ]]
  [[ "$output" == *"prompt file '.standards/agents/spec-pipeline.md' does not exist"* ]]
  [[ "$output" == *"cp .standards/templates/opencode.json.bridge opencode.json"* ]]
}

@test "ADR0037-13: bridge check fails when opencode.json is missing" {
  run "$BRIDGE"
  [ "$status" -eq 1 ]
  [[ "$output" == *"not found"* ]]
}

# ── run-spec-build.sh wiring ─────────────────────────────────────────────────
stub() { printf '#!/usr/bin/env bash\necho "%s $*" >> "%s"\nexit %s\n' "$1" "$CALLS" "${2:-0}" > "$STUBS/$1"; chmod +x "$STUBS/$1"; }

driver_fixture() {
  STUBS="$BATS_TEST_TMPDIR/stubs"; CALLS="$BATS_TEST_TMPDIR/calls"; mkdir -p "$STUBS"
  mkdir -p specs/001-x/20-acceptance
  echo "# Tasks" > specs/001-x/10-tasks.md
  echo "# AC" > specs/001-x/20-acceptance/AC-001-01.md
  for s in judge builder specifier trace secrets audit goal mut pr ci deploy budget; do stub "$s"; done
}

@test "ADR0037-14: driver preflight stops on a stale opencode.json before invoking the builder" {
  driver_fixture
  echo '{"agent": {"spec-pipeline": {}}}' > opencode.json
  run env SPEC_JUDGMENT_CMD="$STUBS/judge" "$DRIVER" 001-x
  [ "$status" -eq 1 ]
  [[ "$output" == *"bridge preflight failed"* ]]
  run grep -c builder "$CALLS"
  [ "$output" = "0" ]
}

@test "ADR0037-15: driver defaults to the detected test command and change-scoped principles, and hands the budget to the builder" {
  driver_fixture
  printf '#!/usr/bin/env bash\necho "budget-env=${SPEC_PRINCIPLES_BUDGET:0:17}" >> "%s"\n' "$CALLS" > "$STUBS/builder"
  mkdir -p bin
  printf '#!/usr/bin/env bash\necho "uv $*" >> "%s"\n' "$CALLS" > bin/uv; chmod +x bin/uv
  touch uv.lock
  run env PATH="$CHILD/bin:$PATH" SPEC_JUDGMENT_CMD="$STUBS/judge" SPEC_BUILDER_CMD="$STUBS/builder" \
    SPEC_SPECIFIER_CMD="$STUBS/specifier" SPEC_TRACEABILITY_CMD="$STUBS/trace" \
    SPEC_SECRETS_CMD="$STUBS/secrets" SPEC_AUDIT_CMD="$STUBS/audit" SPEC_GOAL_CONTRACT_CMD="$STUBS/goal" \
    SPEC_MUTATION_CMD="$STUBS/mut" SPEC_PR_CMD="$STUBS/pr" SPEC_CI_CHECK_CMD="$STUBS/ci" \
    SPEC_DEPLOY_CMD="$STUBS/deploy" SPEC_RISK_CMD=/nonexistent "$DRIVER" 001-x
  [ "$status" -eq 0 ]
  run cat "$CALLS"
  [[ "$output" == *"budget-env=principles-budget"* ]]
  [[ "$output" == *"uv run pytest"* ]]
}

# ── spec 055: Node test-command detection ────────────────────────────────────
@test "AC-055-07: test and test:e2e scripts both run" {
  rm pyproject.toml
  echo '{"scripts": {"test": "x", "test:e2e": "y"}}' > package.json
  run "$DEFAULTS" test-cmd
  [ "$status" -eq 0 ]; [ "$output" = "npm test && npm run test:e2e" ]
}

@test "AC-055-08: test-only package.json is unchanged" {
  rm pyproject.toml
  echo '{"scripts": {"test": "x"}}' > package.json
  run "$DEFAULTS" test-cmd; [ "$output" = "npm test" ]
}

@test "AC-055-09: no test script falls through to go.mod" {
  rm pyproject.toml; echo '{}' > package.json; echo 'module x' > go.mod
  run "$DEFAULTS" test-cmd; [ "$output" = "go test ./..." ]
}

@test "AC-055-10: no test script and no other stack fails loudly" {
  rm pyproject.toml; echo '{"scripts": {"build": "x"}}' > package.json
  run "$DEFAULTS" test-cmd
  [ "$status" -eq 1 ]; [[ "$output" == *"no test stack detected"* ]]
}

@test "AC-055-11: test outside scripts does not count" {
  rm pyproject.toml; echo 'module x' > go.mod
  echo '{"name": "test", "scripts": {"lint": "x"}}' > package.json
  run "$DEFAULTS" test-cmd; [ "$output" = "go test ./..." ]
}

@test "AC-055-12: python keeps precedence over node" {
  echo '{"scripts": {"test": "x"}}' > package.json
  run "$DEFAULTS" test-cmd; [[ "$output" == *"pytest"* ]]
}

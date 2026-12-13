#!/usr/bin/env bats
# ac-046-capability.bats — acceptance tests for spec 046 Task 2
# (specs/046-one-agent-per-task/20-acceptance/AC-046-capability-config.md).
# The capability a run may assume is declared per machine, never by the agent.

load test_helper
bats_require_minimum_version 1.5.0

CHECK="$REPO_ROOT/scripts/check-capability-env.sh"
GUARD="$REPO_ROOT/scripts/guard-env.sh"
EXAMPLE="$REPO_ROOT/config/capability.local.env.example"
ENVRC="$REPO_ROOT/templates/.envrc.example"

setup() { setup_tmpdir; }
teardown() { teardown_tmpdir; }

# make_cap_fixture <dir> — a clean capability fixture in its own git repo.
make_cap_fixture() {
  local dir="$1"
  mkdir -p "$dir/config"
  printf '%s\n' \
    'SPEC_IMPLEMENTER_CLASS=unknown' \
    'SPEC_VERIFIER_CLASS=unknown' > "$dir/config/capability.local.env.example"
  printf '%s\n' 'config/capability.local.env' > "$dir/.gitignore"
  git -C "$dir" init -q
  git -C "$dir" config user.email "test@example.com"
  git -C "$dir" config user.name "Test"
}

# ── AC-046-05 — exactly two keys from the closed set ────────────────────────

@test "AC-046-05: the example defines exactly the two capability keys once each" {
  local keys
  keys="$(grep -E '^[A-Za-z_][A-Za-z0-9_]*=' "$EXAMPLE" | cut -d= -f1)"
  [ "$(printf '%s\n' "$keys" | grep -cx 'SPEC_IMPLEMENTER_CLASS')" -eq 1 ]
  [ "$(printf '%s\n' "$keys" | grep -cx 'SPEC_VERIFIER_CLASS')" -eq 1 ]
  [ "$(printf '%s\n' "$keys" | grep -c .)" -eq 2 ]
  grep -qx 'SPEC_IMPLEMENTER_CLASS=unknown' "$EXAMPLE"
  grep -qx 'SPEC_VERIFIER_CLASS=unknown' "$EXAMPLE"
}

@test "AC-046-05: every value is an abstract class from the closed set" {
  local value
  while IFS='=' read -r _ value; do
    case "$value" in
      frontier|standard|small|unknown) : ;;
      *) echo "value outside the closed set: $value" >&2; return 1 ;;
    esac
  done < <(grep -E '^[A-Za-z_][A-Za-z0-9_]*=' "$EXAMPLE")
}

# ── AC-046-06 — no vendor or model id in the example ────────────────────────

@test "AC-046-06: the example carries no vendor token and no slashed value" {
  run grep -Eiq "deep""seek|anthro""pic|open""ai|gem""ini|gp""t-|clau""de-" "$EXAMPLE"
  [ "$status" -ne 0 ]
  run grep -E '^[A-Za-z_][A-Za-z0-9_]*=.*/' "$EXAMPLE"
  [ "$status" -ne 0 ]
}

# ── AC-046-07 — gitignored real file; loader overrides; guard owns both ─────

@test "AC-046-07: the real capability file is gitignored and untracked" {
  run grep -qxF 'config/capability.local.env' "$REPO_ROOT/.gitignore"
  [ "$status" -eq 0 ]
  run git -C "$REPO_ROOT" check-ignore -q -- config/capability.local.env
  [ "$status" -eq 0 ]
  run git -C "$REPO_ROOT" ls-files -- config/capability.local.env
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

@test "AC-046-07: the loader reads the capability example before the real file" {
  local example_line real_line
  grep -qxF 'dotenv_if_exists config/capability.local.env.example' "$ENVRC"
  grep -qxF 'dotenv_if_exists config/capability.local.env' "$ENVRC"
  example_line="$(grep -nE '^dotenv_if_exists config/capability\.local\.env\.example$' "$ENVRC" | cut -d: -f1)"
  real_line="$(grep -nE '^dotenv_if_exists config/capability\.local\.env$' "$ENVRC" | cut -d: -f1)"
  [ -n "$example_line" ]
  [ -n "$real_line" ]
  [ "$example_line" -lt "$real_line" ]
}

@test "AC-046-07: guard --staged refuses a staged capability file and names it" {
  local repo="$TMPDIR_HELPER/staged"
  make_cap_fixture "$repo"
  printf 'SPEC_IMPLEMENTER_CLASS=standard\n' > "$repo/config/capability.local.env"
  git -C "$repo" add -f config/capability.local.env
  run bash "$GUARD" --staged "$repo"
  [ "$status" -eq 1 ]
  [[ "$output" == *"config/capability.local.env is staged"* ]]
  [[ "$output" == *"git reset config/capability.local.env"* ]]
}

@test "AC-046-07: guard default refuses a tracked capability file and names it" {
  local repo="$TMPDIR_HELPER/tracked"
  make_cap_fixture "$repo"
  printf 'SPEC_IMPLEMENTER_CLASS=standard\n' > "$repo/config/capability.local.env"
  git -C "$repo" add -f config/capability.local.env
  git -C "$repo" commit -qm capability
  run bash "$GUARD" "$repo"
  [ "$status" -eq 1 ]
  [[ "$output" == *"config/capability.local.env is tracked"* ]]
  [[ "$output" == *"git rm --cached config/capability.local.env"* ]]
}

@test "AC-046-07: the committed example stays trackable by the guard" {
  local repo="$TMPDIR_HELPER/example"
  make_cap_fixture "$repo"
  git -C "$repo" add config/capability.local.env.example
  run bash "$GUARD" --staged "$repo"
  [ "$status" -eq 0 ]
  [[ "$output" == *"PASS"* ]]
}

# ── AC-046-08 — the checker validates the contract and fails closed ─────────

@test "AC-046-08: the checker is executable and passes on the committed tree" {
  [ -x "$CHECK" ]
  run bash "$CHECK" "$REPO_ROOT"
  [ "$status" -eq 0 ]
  [[ "$output" == *"PASS"* ]]
}

@test "AC-046-08: --self-test proves every failure mode on fixtures" {
  run bash "$CHECK" --self-test
  [ "$status" -eq 0 ]
  [[ "$output" == *"SELF-TEST PASS"* ]]
  [[ "$output" == *"bad-value -> exit 1"* ]]
  [[ "$output" == *"vendor -> exit 1"* ]]
  [[ "$output" == *"tracked -> exit 1"* ]]
  [[ "$output" == *"missing -> exit 2"* ]]
}

@test "AC-046-08: a value outside the closed set exits 1 with a FAIL line" {
  local repo="$TMPDIR_HELPER/bad-value"
  make_cap_fixture "$repo"
  printf 'SPEC_VERIFIER_CLASS=super\n' >> "$repo/config/capability.local.env.example"
  run bash "$CHECK" "$repo"
  [ "$status" -eq 1 ]
  [[ "$output" == FAIL\ AC-046-05* ]]
  [[ "$output" == *"outside the closed set"* ]]
}

@test "AC-046-08: a vendor token exits 1 with a FAIL line" {
  local repo="$TMPDIR_HELPER/vendor"
  make_cap_fixture "$repo"
  printf '# deepseek\n' >> "$repo/config/capability.local.env.example"
  run bash "$CHECK" "$repo"
  [ "$status" -eq 1 ]
  [[ "$output" == FAIL\ AC-046-06* ]]
  [[ "$output" == *"vendor or model token"* ]]
}

@test "AC-046-08: a tracked real file exits 1 with a FAIL line" {
  local repo="$TMPDIR_HELPER/tracked-check"
  make_cap_fixture "$repo"
  printf 'SPEC_IMPLEMENTER_CLASS=unknown\n' > "$repo/config/capability.local.env"
  git -C "$repo" add -f config/capability.local.env
  run bash "$CHECK" "$repo"
  [ "$status" -eq 1 ]
  [[ "$output" == FAIL\ AC-046-07* ]]
  [[ "$output" == *"is tracked by git"* ]]
}

@test "AC-046-08: a missing fixture exits 2 and prints no PASS line" {
  local repo="$TMPDIR_HELPER/missing"
  make_cap_fixture "$repo"
  rm -f "$repo/config/capability.local.env.example"
  run bash "$CHECK" "$repo"
  [ "$status" -eq 2 ]
  [[ "$output" != *"PASS"* ]]
}

# ── AC-046-09 — no agent decides its own class ──────────────────────────────

@test "AC-046-09: no agent, command, or harness skill reads the class variables" {
  run grep -rE 'SPEC_(IMPLEMENTER|VERIFIER)_CLASS' \
    "$REPO_ROOT/agents" "$REPO_ROOT/commands" "$REPO_ROOT/.agents/skills" 2>/dev/null
  [ "$status" -ne 0 ]
  [ -z "$output" ]
}

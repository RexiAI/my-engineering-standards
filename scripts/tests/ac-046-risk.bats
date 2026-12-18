#!/usr/bin/env bats
# ac-046-risk.bats — acceptance tests for spec 046 Task 5
# (specs/046-one-agent-per-task/20-acceptance/AC-046-risk-profile.md).
# High risk adds deterministic gates and human review, never agents.

load test_helper
bats_require_minimum_version 1.5.0

DETECT="$REPO_ROOT/scripts/detect-risk-profile.sh"
BUILD_CMD="$REPO_ROOT/commands/build.md"
BUILDER="$REPO_ROOT/agents/spec-builder.md"
INDEX="$REPO_ROOT/docs/SPEC_PIPELINE.md"

setup() { setup_tmpdir; }
teardown() { teardown_tmpdir; }

# new_spec <slug> <tasks-body> — a minimal spec folder with 10-tasks.md.
new_spec() {
  local d="$TMPDIR_HELPER/repo/specs/$1"
  mkdir -p "$d/20-acceptance"
  printf '# fixture tasks\n\n%s\n' "$2" > "$d/10-tasks.md"
  : > "$d/20-acceptance/acceptance.md"
  printf '%s\n' "$d"
}

assert_has() {
  [[ "$output" == *"$1"* ]] || { echo "stdout missing: $1" >&2; return 1; }
}

# make_diff_repo <repo> <risky:yes|no> — two commits; the second adds either a
# payments file (risky) or a docs file (not risky).
make_diff_repo() {
  local repo="$1" risky="$2"
  mkdir -p "$repo"
  git -C "$repo" init -q
  git -C "$repo" config user.email "test@example.com"
  git -C "$repo" config user.name "Test"
  echo base > "$repo/README.md"
  git -C "$repo" add .
  git -C "$repo" commit -qm base
  if [ "$risky" = yes ]; then
    mkdir -p "$repo/internal/payments"
    echo charge > "$repo/internal/payments/charge.go"
  else
    mkdir -p "$repo/docs"
    echo doc > "$repo/docs/README.md"
  fi
  git -C "$repo" add .
  git -C "$repo" commit -qm second
}

# ── AC-046-21 — declared high risk keeps one agent and adds the gates ──────

@test "AC-046-21: the detector reads an exact Risk: high line" {
  local d
  d="$(new_spec declared 'Risk: high')"
  run bash "$DETECT" "$d"
  [ "$status" -eq 0 ]
  assert_has 'risk=high'
  assert_has 'reason='
}

@test "AC-046-21: high risk adds risk gates and mandatory human review, never an extra agent (ADR 0035)" {
  local d
  d="$(new_spec declared-frontier 'Risk: high')"
  run bash "$DETECT" "$d"
  [ "$status" -eq 0 ]
  assert_has 'risk=high'
  grep -qi 'risk gates and mandatory human review, never an extra agent' "$BUILD_CMD"
  grep -qF '`Risk: high`' "$BUILDER"
  grep -qi 'mandatory human' "$BUILDER"
}

# ── AC-046-22 — two-agent pipeline never adds a verifier or third agent ────

@test "AC-046-22: high risk never adds an extra agent (resolve-pipeline-mode retired by ADR 0035)" {
  [ ! -e "$REPO_ROOT/scripts/resolve-pipeline-mode.sh" ]
  [ ! -e "$REPO_ROOT/agents/spec-verifier.md" ]
  grep -qi 'never an extra agent' "$INDEX"
  local spec_count
  spec_count="$(find "$REPO_ROOT/agents" -maxdepth 1 -name 'spec-*.md' | wc -l | tr -d ' ')"
  [ "$spec_count" -eq 2 ]
}

# ── AC-046-23 — risk from declared paths and from the real diff ───────────

@test "AC-046-23: named risk paths are language-agnostic" {
  local path d n=0
  for path in \
    'src/auth/session.ts' \
    'src/main/java/com/acme/AuthService.java' \
    'internal/authz.go' \
    'db/migrations/0007_orders.sql' \
    'internal/payments/charge.go'; do
    n=$((n + 1))
    d="$(new_spec "path-$n" "See \`$path\`.")"
    run bash "$DETECT" "$d"
    [ "$status" -eq 0 ]
    assert_has 'risk=high'
    assert_has "reason="
    assert_has "$path"
  done
}

@test "AC-046-23: non-risk paths are standard" {
  local d
  d="$(new_spec no-risk 'See `docs/README.md` and `scripts/x.sh`.')"
  run bash "$DETECT" "$d"
  [ "$status" -eq 0 ]
  assert_has 'risk=standard'
}

@test "AC-046-23: --diff reads the changed-file list and names the match" {
  local repo="$TMPDIR_HELPER/payments-repo"
  make_diff_repo "$repo" yes
  cd "$repo"
  run bash "$DETECT" --diff HEAD~1
  [ "$status" -eq 0 ]
  assert_has 'risk=high'
  assert_has 'reason=diff:internal/payments/charge.go'
}

@test "AC-046-23: --diff never reads 10-tasks.md" {
  local repo="$TMPDIR_HELPER/docs-repo"
  make_diff_repo "$repo" no
  mkdir -p "$repo/specs/fixture"
  printf 'Risk: high\n' > "$repo/specs/fixture/10-tasks.md"
  cd "$repo"
  run bash "$DETECT" --diff HEAD~1
  [ "$status" -eq 0 ]
  assert_has 'risk=standard'
  [[ "$output" != *'risk=high'* ]]
}

@test "AC-046-23: --diff with no matching path is standard" {
  local repo="$TMPDIR_HELPER/clean-diff"
  make_diff_repo "$repo" no
  cd "$repo"
  run bash "$DETECT" --diff HEAD~1
  [ "$status" -eq 0 ]
  assert_has 'risk=standard'
}

# ── AC-046-24 — missing input is an error, never a low-risk guess ─────────

@test "AC-046-24: a missing 10-tasks.md exits 2 and prints no risk line" {
  local d="$TMPDIR_HELPER/repo/specs/no-tasks"
  mkdir -p "$d/20-acceptance"
  run --separate-stderr bash "$DETECT" "$d"
  [ "$status" -eq 2 ]
  [[ "$output" != *'risk='* ]]
  [[ "$stderr" == *'10-tasks.md'* ]]
}

@test "AC-046-24: a base ref that does not resolve exits 2 and prints nothing" {
  local repo="$TMPDIR_HELPER/bad-base"
  make_diff_repo "$repo" yes
  cd "$repo"
  run --separate-stderr bash "$DETECT" --diff does-not-exist
  [ "$status" -eq 2 ]
  [[ "$output" != *'risk='* ]]
  [[ "$stderr" == *'does-not-exist'* ]]
}

@test "AC-046-24: every high-risk fixture keeps the pipeline at or below 2 spec agents" {
  local d
  d="$(new_spec ceiling-high 'Risk: high')"
  run bash "$DETECT" "$d"
  [ "$status" -eq 0 ]
  assert_has 'risk=high'
  local spec_count
  spec_count="$(find "$REPO_ROOT/agents" -maxdepth 1 -name 'spec-*.md' | wc -l | tr -d ' ')"
  [ "$spec_count" -le 2 ]
}

#!/usr/bin/env bats
# ac-046-risk.bats — acceptance tests for spec 046 Task 5
# (specs/046-one-agent-per-task/20-acceptance/AC-046-risk-profile.md).
# High risk adds deterministic gates and human review, never agents.

load test_helper
bats_require_minimum_version 1.5.0

DETECT="$REPO_ROOT/scripts/detect-risk-profile.sh"
RESOLVE="$REPO_ROOT/scripts/resolve-pipeline-mode.sh"
RISK_GATES="check-no-hardcoded-secrets.sh,check-code-principles.sh,check-scenario-traceability.sh,run-mutation.sh"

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

resolve() { # resolve <implementer> <verifier> <spec-dir>
  run --separate-stderr env SPEC_IMPLEMENTER_CLASS="$1" SPEC_VERIFIER_CLASS="$2" \
    bash "$RESOLVE" "$3"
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

@test "AC-046-21: frontier stays single and adds the risk gates" {
  local d
  d="$(new_spec declared-frontier 'Risk: high')"
  resolve frontier frontier "$d"
  [ "$status" -eq 0 ]
  assert_has 'profile=single'
  assert_has 'implements=1'
  assert_has 'human_review=required'
  assert_has "required_gates=$RISK_GATES"
  assert_has 'reason=frontier-class'
}

# ── AC-046-22 — high risk on a split class still uses two agents ───────────

@test "AC-046-22: standard/standard keeps split and two agents on high risk" {
  local d
  d="$(new_spec declared-standard 'Risk: high')"
  resolve standard standard "$d"
  [ "$status" -eq 0 ]
  assert_has 'profile=split'
  assert_has 'implements=2'
  assert_has 'human_review=required'
  assert_has "required_gates=$RISK_GATES"
  [[ "$output" != *'verifier2'* ]]
  [[ "$output" != *'implements=3'* ]]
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

@test "AC-046-24: every high-risk fixture keeps implements at or below 2" {
  local impl ver d implements
  for impl in frontier standard small unknown; do
    for ver in frontier standard small unknown; do
      d="$(new_spec "ceiling-$impl-$ver" 'Risk: high')"
      resolve "$impl" "$ver" "$d"
      [ "$status" -eq 0 ]
      implements="$(printf '%s\n' "$output" | sed -n 's/^implements=//p')"
      [ "$implements" -le 2 ]
    done
  done
}

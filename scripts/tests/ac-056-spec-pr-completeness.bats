#!/usr/bin/env bats
# ac-056-spec-pr-completeness.bats — acceptance tests for spec 056
# (specs/056-spec-pr-completeness/20-acceptance/AC-056-*.md).

load test_helper
bats_require_minimum_version 1.5.0

SCRIPT="$REPO_ROOT/scripts/run-spec-build.sh"
SLUG=056-sample

setup() {
  setup_tmpdir
  WORK="$BATS_TEST_TMPDIR/repo"
  STUBS="$BATS_TEST_TMPDIR/stubs"
  CALL_LOG="$BATS_TEST_TMPDIR/calls.log"
  mkdir -p "$WORK/specs/$SLUG/20-acceptance" "$WORK/docs/changes" "$STUBS"
  : > "$CALL_LOG"
  printf '# Tasks\n' > "$WORK/specs/$SLUG/10-tasks.md"
  printf '# AC\n' > "$WORK/specs/$SLUG/20-acceptance/AC-056-01.md"
  printf '# Report\n- traceability: PASS\n## Mutation testing\n- Status: PASS\n' > "$WORK/specs/$SLUG/30-report.md"
  for n in judgment builder specifier tests trace principles secrets audit goal mutation pr ci deploy; do
    make_stub "$n" 0
  done
}

teardown() { teardown_tmpdir; }

make_stub() {
  printf '#!/usr/bin/env bash\necho "%s $*" >> "%s"\nexit %s\n' "$1" "$CALL_LOG" "$2" > "$STUBS/$1"
  chmod +x "$STUBS/$1"
}

run_driver() {
  run --separate-stderr env \
    SPEC_JUDGMENT_CMD="$STUBS/judgment" SPEC_SPECIFIER_CMD="$STUBS/specifier" \
    SPEC_BUILDER_CMD="$STUBS/builder" SPEC_TEST_CMD="$STUBS/tests" \
    SPEC_TRACEABILITY_CMD="$STUBS/trace" SPEC_PRINCIPLES_CMD="$STUBS/principles" \
    SPEC_SECRETS_CMD="$STUBS/secrets" SPEC_AUDIT_CMD="$STUBS/audit" \
    SPEC_GOAL_CONTRACT_CMD="$STUBS/goal" SPEC_MUTATION_CMD="$STUBS/mutation" \
    SPEC_PR_CMD="$STUBS/pr" SPEC_CI_CHECK_CMD="$STUBS/ci" SPEC_DEPLOY_CMD="$STUBS/deploy" \
    SPEC_RISK_CMD=/nonexistent SPEC_BUDGET_CMD=/bin/true \
    bash -c "cd '$WORK' && '$SCRIPT' $*"
}

@test "AC-056-01 resume with 5c and 5d missing runs deploy then 5d only" {
  run_driver --resume "$SLUG"
  [ "$status" -eq 0 ]
  [ "$(cat "$CALL_LOG")" = "deploy specs/$SLUG
pr --stage 5d $SLUG" ]
}

@test "AC-056-02 resume with only 5d missing runs only 5d" {
  printf 'Verdict: PASS\n' > "$WORK/specs/$SLUG/40-deploy.md"
  run_driver --resume "$SLUG"
  [ "$status" -eq 0 ]
  [ "$(cat "$CALL_LOG")" = "pr --stage 5d $SLUG" ]
}

@test "AC-056-03 resume with both done invokes nothing" {
  printf 'Verdict: PASS\n' > "$WORK/specs/$SLUG/40-deploy.md"
  echo x > "$WORK/docs/changes/$SLUG.md"
  run_driver --resume "$SLUG"
  [ "$status" -eq 0 ]
  [[ "$output" == *"already complete"* ]]
  [ ! -s "$CALL_LOG" ]
}

@test "AC-056-04 resume without 30-report.md refuses" {
  rm "$WORK/specs/$SLUG/30-report.md"
  run_driver --resume "$SLUG"
  [ "$status" -eq 1 ]
  [ ! -s "$CALL_LOG" ]
}

@test "AC-056-05 resume with non-green 30-report.md refuses" {
  printf -- '- gate: FAIL\n' >> "$WORK/specs/$SLUG/30-report.md"
  run_driver --resume "$SLUG"
  [ "$status" -eq 1 ]
  [ ! -s "$CALL_LOG" ]
}

@test "AC-056-06 resume with escalated deploy refuses and skips 5d" {
  printf 'Verdict: ESCALATED\n' > "$WORK/specs/$SLUG/40-deploy.md"
  run_driver --resume "$SLUG"
  [ "$status" -eq 1 ]
  ! grep -q '^pr' "$CALL_LOG"
}

# --- check-specs-archived.sh --report ---

seed_unarchived_repo() {
  local repo="$BATS_TEST_TMPDIR/arch"
  mkdir -p "$repo/specs/901-x"
  echo r > "$repo/specs/901-x/30-report.md"
  git -C "$repo" init -q
  git -C "$repo" config user.email t@example.com
  git -C "$repo" config user.name T
  git -C "$repo" add -A
  git -C "$repo" commit -qm seed
  echo "$repo"
}

@test "AC-056-07 --report warns with resume command and exits 0" {
  local repo; repo="$(seed_unarchived_repo)"
  run bash -c "cd '$repo' && bash '$REPO_ROOT/scripts/check-specs-archived.sh' --report"
  [ "$status" -eq 0 ]
  [[ "$output" == *"::warning::"* ]]
  [[ "$output" == *"901-x"* ]]
  [[ "$output" == *"scripts/run-spec-build.sh --resume 901-x"* ]]
}

@test "AC-056-08 default mode still fails" {
  local repo; repo="$(seed_unarchived_repo)"
  run bash -c "cd '$repo' && bash '$REPO_ROOT/scripts/check-specs-archived.sh'"
  [ "$status" -eq 1 ]
}

@test "AC-056-09 self-ci wires report on draft and keeps strict step condition" {
  local wf="$REPO_ROOT/.github/workflows/self-ci.yml"
  grep -B3 'check-specs-archived.sh --report' "$wf" | grep -q 'draft == true'
  grep -B3 'run: ./scripts/check-specs-archived.sh$' "$wf" | grep -q 'draft == false'
}

# --- resume command on stop ---

@test "AC-056-10 stop after 5b ends stderr with resume command" {
  make_stub deploy 1
  run_driver "$SLUG"
  [ "$status" -eq 1 ]
  [ "${stderr_lines[-1]}" = "Resume with: scripts/run-spec-build.sh --resume $SLUG" ]
}

@test "AC-056-11 stop before 5b has no resume command" {
  make_stub mutation 1
  run_driver "$SLUG"
  [ "$status" -eq 1 ]
  [[ "$stderr" != *"--resume"* ]]
}

# --- operator rule ---

@test "AC-056-12 AGENTS.md carries the operator rule" {
  grep -qF 'docs/changes/<slug>.md' "$REPO_ROOT/AGENTS.md"
  grep -qF 'gh pr checks <n> --watch' "$REPO_ROOT/AGENTS.md"
  grep -qi 'partial check list is forbidden' "$REPO_ROOT/AGENTS.md"
}

@test "AC-056-13 pr-opener.md carries the operator rule" {
  local f="$REPO_ROOT/docs/spec-pipeline/pr-opener.md"
  grep -qF 'docs/changes/<slug>.md' "$f"
  grep -qF 'gh pr checks <n> --watch' "$f"
  grep -qi 'partial check list is forbidden' "$f"
}

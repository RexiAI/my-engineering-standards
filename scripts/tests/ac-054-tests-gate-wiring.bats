#!/usr/bin/env bats
# ac-054-tests-gate-wiring.bats — acceptance tests for spec 054 Task 3
# (specs/054-child-test-command/20-acceptance/AC-054-tests-gate-wiring.md).
# The tests gate resolves its command via resolve_test_cmd, records the exact
# resolved command in the gate output, and passes that line in failure evidence.

load test_helper
bats_require_minimum_version 1.5.0

SCRIPT="$REPO_ROOT/scripts/run-spec-build.sh"
FIXTURES="$REPO_ROOT/scripts/tests/fixtures"
BASH_BIN="$(command -v bash)"
NO_DETECT_MSG='tests: no test command detected; set SPEC_TEST_CMD'

setup() {
  setup_tmpdir
  WORK="$BATS_TEST_TMPDIR/work"
  STUBS="$BATS_TEST_TMPDIR/stubs"
  CALL_LOG="$BATS_TEST_TMPDIR/calls.log"
  mkdir -p "$WORK" "$STUBS"
}

teardown() {
  teardown_tmpdir
}

run_tests_gate() { # run_tests_gate <repo> <out_file> [VAR=VAL...]
  local repo="$1" out="$2"
  shift 2
  run env -u SPEC_TEST_CMD "$@" "$BASH_BIN" -c '
    source "$1" || exit 90
    cd "$2" || exit 91
    run_one_local_gate 054-sample tests "$3"
  ' _ "$SCRIPT" "$repo" "$out"
}

make_ok_stub() { # make_ok_stub <name> [log-calls]
  local name="$1" log="$2"
  cat > "$STUBS/$name" <<EOF
#!/usr/bin/env bash
echo "$name \$*" >> "$log"
exit 0
EOF
  chmod +x "$STUBS/$name"
}

@test "AC-054-21 — no detected command fails the tests gate explicitly" {
  local repo="$WORK/empty" out="$WORK/empty-out.txt"
  cp -R "$FIXTURES/empty" "$repo"
  local canary_bin="$WORK/canary-bin" marker="$WORK/test-was-run"
  mkdir -p "$canary_bin"
  cat > "$canary_bin/npm" <<EOF
#!/usr/bin/env bash
touch "$marker"
exit 0
EOF
  chmod +x "$canary_bin/npm"
  run_tests_gate "$repo" "$out" PATH="$canary_bin:$PATH"
  [ "$status" -ne 0 ]
  printf '%s\n' "$(cat "$out")" | grep -qxF "$NO_DETECT_MSG"
  [[ "$(cat "$out")" != *'tests: command:'* ]]
  [ ! -e "$marker" ]
}

@test "AC-054-22 — gate output names the resolved test command" {
  local repo="$WORK/pkg" out="$WORK/pkg-out.txt"
  cp -R "$FIXTURES/package-test" "$repo"
  local bin="$WORK/npm-bin" log="$WORK/npm.log"
  mkdir -p "$bin"
  cat > "$bin/npm" <<EOF
#!/usr/bin/env bash
printf 'npm invoked %s\n' "\$*" > "$log"
exit 0
EOF
  chmod +x "$bin/npm"
  run_tests_gate "$repo" "$out" PATH="$bin:$PATH"
  [ "$status" -eq 0 ]
  grep -qxF 'tests: command: npm test' "$out"
  [ "$(sed -n '1p' "$log")" = 'npm invoked test' ]
}

@test "AC-054-23 — failing-gate evidence names the resolved test command" {
  local spec="$WORK/specs/054-sample"
  mkdir -p "$spec/20-acceptance"
  printf '# Tasks\n' > "$spec/10-tasks.md"
  printf '# AC\n## AC-054-01 — sample\n' > "$spec/20-acceptance/AC-054-01.md"
  printf '# Report\n' > "$spec/30-report.md"

  local fail_stub="$STUBS/fail-tests"
  cat > "$fail_stub" <<'EOF'
#!/usr/bin/env bash
echo "resolved test command failed"
exit 1
EOF
  chmod +x "$fail_stub"

  local names=(judgment-preflight.sh spec-specifier check-scenario-traceability.sh \
    check-code-principles.sh check-no-hardcoded-secrets.sh check-audit-trail.sh \
    check-goal-contract.sh run-mutation.sh open-spec-pr.sh gh-ci-check \
    verify-production-deploy.sh detect-risk-profile.sh)
  local name
  for name in "${names[@]}"; do
    make_ok_stub "$name" "$CALL_LOG"
  done
  printf '#!/usr/bin/env bash\necho "risk=standard"\n' > "$STUBS/detect-risk-profile.sh"
  chmod +x "$STUBS/detect-risk-profile.sh"

  cat > "$STUBS/spec-builder" <<'EOF'
#!/usr/bin/env bash
{
  printf 'BUILD phase=%s round=%s\n' "${SPEC_FIX_PHASE:-init}" "${SPEC_FIX_ROUND:-0}"
  printf 'EVIDENCE_BEGIN\n%s\nEVIDENCE_END\n' "${SPEC_FIX_EVIDENCE:-}"
} >> "$CALL_LOG"
exit 0
EOF
  chmod +x "$STUBS/spec-builder"

  run env \
    CALL_LOG="$CALL_LOG" \
    SPEC_JUDGMENT_CMD="$STUBS/judgment-preflight.sh" \
    SPEC_SPECIFIER_CMD="$STUBS/spec-specifier" \
    SPEC_BUILDER_CMD="$STUBS/spec-builder" \
    SPEC_TEST_CMD="$fail_stub" \
    SPEC_TRACEABILITY_CMD="$STUBS/check-scenario-traceability.sh" \
    SPEC_PRINCIPLES_CMD="$STUBS/check-code-principles.sh" \
    SPEC_SECRETS_CMD="$STUBS/check-no-hardcoded-secrets.sh" \
    SPEC_AUDIT_CMD="$STUBS/check-audit-trail.sh" \
    SPEC_GOAL_CONTRACT_CMD="$STUBS/check-goal-contract.sh" \
    SPEC_RISK_CMD="$STUBS/detect-risk-profile.sh" \
    SPEC_MUTATION_CMD="$STUBS/run-mutation.sh" \
    SPEC_PR_CMD="$STUBS/open-spec-pr.sh" \
    SPEC_CI_CHECK_CMD="$STUBS/gh-ci-check" \
    SPEC_DEPLOY_CMD="$STUBS/verify-production-deploy.sh" \
    bash -c "cd '$WORK' && '$SCRIPT' 054-sample"
  [ "$status" -ne 0 ]
  grep -qF 'BUILD phase=1 round=1' "$CALL_LOG"
  grep -qF '[tests]' "$CALL_LOG"
  grep -qF 'tests: command: '"$fail_stub" "$CALL_LOG"
  grep -qF 'resolved test command failed' "$CALL_LOG"
}

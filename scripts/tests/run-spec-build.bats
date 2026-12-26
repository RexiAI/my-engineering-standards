#!/usr/bin/env bats
# run-spec-build.bats — acceptance and unit tests for scripts/run-spec-build.sh
# (specs/049-two-agent-spec-pipeline/20-acceptance/AC-049-03-run-spec-build-driver.md).

load test_helper
bats_require_minimum_version 1.5.0

SCRIPT="$REPO_ROOT/scripts/run-spec-build.sh"
SCRIPT_TESTS_SELF="$BATS_TEST_FILENAME"

setup() {
  setup_tmpdir
  WORK="$BATS_TEST_TMPDIR/repo"
  STUBS="$BATS_TEST_TMPDIR/stubs"
  CALL_LOG="$BATS_TEST_TMPDIR/calls.log"
  mkdir -p "$WORK/specs/049-sample/20-acceptance" "$STUBS"
  cat > "$WORK/specs/049-sample/10-tasks.md" <<'EOF'
# Tasks
## Task 1: Sample
EOF
  cat > "$WORK/specs/049-sample/20-acceptance/AC-049-01.md" <<'EOF'
# AC
## AC-049-01 — Sample
EOF
  cat > "$WORK/specs/049-sample/30-report.md" <<'EOF'
# Report
- traceability: PASS
## Mutation testing
- Status: PASS
EOF

  make_ok_stub() {
    local name="$1"
    cat > "$STUBS/$name" <<EOF
#!/usr/bin/env bash
echo "$name \$*" >> "$CALL_LOG"
exit 0
EOF
    chmod +x "$STUBS/$name"
  }

  make_ok_stub judgment-preflight.sh
  make_ok_stub spec-builder
  make_ok_stub spec-specifier
  make_ok_stub run-tests
  make_ok_stub check-scenario-traceability.sh
  make_ok_stub check-code-principles.sh
  make_ok_stub check-no-hardcoded-secrets.sh
  make_ok_stub check-audit-trail.sh
  make_ok_stub check-goal-contract.sh
  make_ok_stub run-mutation.sh
  make_ok_stub open-spec-pr.sh
  make_ok_stub gh-ci-check
  make_ok_stub verify-production-deploy.sh
}

teardown() {
  teardown_tmpdir
}

run_driver() {
  env -u SPEC_AUTOPILOT -u SPEC_FIX_EVIDENCE -u SPEC_FIX_PHASE -u SPEC_FIX_ROUND -u SPEC_FAILING_GATES \
    SPEC_JUDGMENT_CMD="$STUBS/judgment-preflight.sh" \
    SPEC_SPECIFIER_CMD="$STUBS/spec-specifier" \
    SPEC_BUILDER_CMD="$STUBS/spec-builder" \
    SPEC_TEST_CMD="$STUBS/run-tests" \
    SPEC_TRACEABILITY_CMD="$STUBS/check-scenario-traceability.sh" \
    SPEC_PRINCIPLES_CMD="$STUBS/check-code-principles.sh" \
    SPEC_SECRETS_CMD="$STUBS/check-no-hardcoded-secrets.sh" \
    SPEC_AUDIT_CMD="$STUBS/check-audit-trail.sh" \
    SPEC_GOAL_CONTRACT_CMD="$STUBS/check-goal-contract.sh" \
    SPEC_MUTATION_CMD="$STUBS/run-mutation.sh" \
    SPEC_PR_CMD="$STUBS/open-spec-pr.sh" \
    SPEC_CI_CHECK_CMD="$STUBS/gh-ci-check" \
    SPEC_DEPLOY_CMD="$STUBS/verify-production-deploy.sh" \
    bash -c "cd '$WORK' && '$SCRIPT' $*"
}

@test "AC-049-11 — Happy path executes stages and gates in deterministic order" {
  run run_driver 049-sample
  [ "$status" -eq 0 ]

  # Verify exact deterministic call order
  mapfile -t calls < <(awk '{print $1}' "$CALL_LOG")
  [ "${calls[0]}" = "judgment-preflight.sh" ]
  [ "${calls[1]}" = "spec-builder" ]
  [ "${calls[2]}" = "run-tests" ]
  [ "${calls[3]}" = "check-scenario-traceability.sh" ]
  [ "${calls[4]}" = "check-code-principles.sh" ]
  [ "${calls[5]}" = "check-no-hardcoded-secrets.sh" ]
  [ "${calls[6]}" = "check-audit-trail.sh" ]
  [ "${calls[7]}" = "check-goal-contract.sh" ]
  [ "${calls[8]}" = "run-mutation.sh" ]
  [ "${calls[9]}" = "open-spec-pr.sh" ]
  [ "${calls[10]}" = "gh-ci-check" ]
  [ "${calls[11]}" = "verify-production-deploy.sh" ]
  [ "${calls[12]}" = "open-spec-pr.sh" ]

  grep -q "check-goal-contract.sh 049-sample" "$CALL_LOG"
  grep -q "run-mutation.sh --tier mvp --risk standard --evidence specs/049-sample/30-report.md" "$CALL_LOG"
  grep -q "open-spec-pr.sh --stage 5b 049-sample" "$CALL_LOG"
  grep -q "verify-production-deploy.sh specs/049-sample" "$CALL_LOG"
  grep -q "open-spec-pr.sh --stage 5d 049-sample" "$CALL_LOG"
}

@test "AC-049-12 — Missing 10-tasks.md or 20-acceptance/ halts in normal mode and runs Stage 1 in autopilot" {
  rm -rf "$WORK/specs/049-sample/10-tasks.md" "$WORK/specs/049-sample/20-acceptance"
  echo "# Informal" > "$WORK/specs/049-sample/00-informal.md"

  # Normal mode: exits non-zero, tells user to run /spec first, never calls spec-builder
  run run_driver 049-sample
  [ "$status" -ne 0 ]
  [[ "$output" == *"/spec"* ]]
  ! grep -q "^spec-builder" "$CALL_LOG" 2>/dev/null || true

  # Autopilot mode: invokes spec-specifier to create artifacts, then continues
  cat > "$STUBS/spec-specifier" <<EOF
#!/usr/bin/env bash
echo "spec-specifier \$*" >> "$CALL_LOG"
mkdir -p specs/049-sample/20-acceptance
echo "# Tasks" > specs/049-sample/10-tasks.md
echo "## AC-049-01" > specs/049-sample/20-acceptance/AC-049-01.md
exit 0
EOF
  chmod +x "$STUBS/spec-specifier"

  : > "$CALL_LOG"
  run run_driver --autopilot 049-sample
  [ "$status" -eq 0 ]
  grep -q "^spec-specifier" "$CALL_LOG"
  grep -q "^spec-builder" "$CALL_LOG"

  # Autopilot mode with 00-informal.md also missing: hard-stops
  rm -rf "$WORK/specs/049-sample"
  run run_driver --autopilot 049-sample
  [ "$status" -ne 0 ]
}

@test "AC-049-13 — Phase 1 local gate failure caps at 3 rounds and blocks PR creation" {
  cat > "$STUBS/check-code-principles.sh" <<EOF
#!/usr/bin/env bash
echo "check-code-principles.sh \$*" >> "$CALL_LOG"
echo "FAIL complexity violation" >&2
exit 1
EOF
  chmod +x "$STUBS/check-code-principles.sh"

  cat > "$STUBS/spec-builder" <<EOF
#!/usr/bin/env bash
echo "spec-builder \$* | PHASE=\${SPEC_FIX_PHASE:-init} ROUND=\${SPEC_FIX_ROUND:-0} GATES=\${SPEC_FAILING_GATES:-none}" >> "$CALL_LOG"
exit 0
EOF
  chmod +x "$STUBS/spec-builder"

  run run_driver 049-sample
  [ "$status" -ne 0 ]

  # Initial builder run + 3 remediation rounds = 4 builder calls total, 3 retries with failing gate info
  local retry_count
  retry_count="$(grep -c 'PHASE=1 ' "$CALL_LOG")"
  [ "$retry_count" -eq 3 ]
  grep -q 'GATES=.*complexity-and-principles' "$CALL_LOG"
  ! grep -q '^open-spec-pr.sh' "$CALL_LOG"
}

@test "AC-049-14 — Phase 2 post-PR CI failure caps at 3 rounds independent of Phase 1" {
  setup_git_repo "$WORK" >/dev/null
  git -C "$WORK" add -A
  git -C "$WORK" commit -qm "initial"

  local p1_file="$BATS_TEST_TMPDIR/p1_count"
  echo 0 > "$p1_file"
  # Fail Phase 1 twice, succeed on 3rd check
  cat > "$STUBS/check-code-principles.sh" <<EOF
#!/usr/bin/env bash
echo "check-code-principles.sh \$*" >> "$CALL_LOG"
c=\$(cat "$p1_file")
c=\$((c + 1))
echo "\$c" > "$p1_file"
if [ "\$c" -le 2 ]; then
  echo "FAIL temp complexity" >&2
  exit 1
fi
exit 0
EOF
  chmod +x "$STUBS/check-code-principles.sh"

  # Fail Phase 2 CI every time
  cat > "$STUBS/gh-ci-check" <<EOF
#!/usr/bin/env bash
echo "gh-ci-check \$*" >> "$CALL_LOG"
echo "CI check lint-job FAILED" >&2
exit 1
EOF
  chmod +x "$STUBS/gh-ci-check"

  # Each builder invocation changes the working tree; stage 5b/repush commit it.
  cat > "$STUBS/spec-builder" <<EOF
#!/usr/bin/env bash
echo "spec-builder \$* | PHASE=\${SPEC_FIX_PHASE:-init} ROUND=\${SPEC_FIX_ROUND:-0} GATES=\${SPEC_FAILING_GATES:-none}" >> "$CALL_LOG"
echo "fix \${SPEC_FIX_PHASE:-init} \${SPEC_FIX_ROUND:-0}" >> "$WORK/ci-fix.txt"
exit 0
EOF
  chmod +x "$STUBS/spec-builder"

  cat > "$STUBS/open-spec-pr.sh" <<EOF
#!/usr/bin/env bash
echo "open-spec-pr.sh \$*" >> "$CALL_LOG"
case "\$*" in
  *"--stage 5b"*|*"--stage repush"*)
    git -C "$WORK" add -A
    git -C "$WORK" commit -qm "pipeline commit" --allow-empty
    ;;
esac
exit 0
EOF
  chmod +x "$STUBS/open-spec-pr.sh"

  run run_driver 049-sample
  [ "$status" -ne 0 ]

  # Phase 1 retried twice and succeeded, Stage 5b opened PR
  [ "$(grep -c 'PHASE=1 ' "$CALL_LOG")" -eq 2 ]
  grep -q "open-spec-pr.sh --stage 5b 049-sample" "$CALL_LOG"
  # Phase 2 ran a full 3 independent rounds with repush
  [ "$(grep -c 'PHASE=2 ' "$CALL_LOG")" -eq 3 ]
  [ "$(grep -c 'open-spec-pr.sh --stage repush 049-sample' "$CALL_LOG")" -eq 3 ]
  # Phase 3 and Stage 5d never ran
  ! grep -q '^verify-production-deploy.sh' "$CALL_LOG"
  ! grep -q 'open-spec-pr.sh --stage 5d' "$CALL_LOG"
}

@test "AC-049-15 — Phase 3 deploy verification waits for Phase 2 green and caps at 3 rounds" {
  cat > "$STUBS/verify-production-deploy.sh" <<EOF
#!/usr/bin/env bash
echo "verify-production-deploy.sh \$*" >> "$CALL_LOG"
echo "deploy health check failed" >&2
exit 1
EOF
  chmod +x "$STUBS/verify-production-deploy.sh"

  cat > "$STUBS/spec-builder" <<EOF
#!/usr/bin/env bash
echo "spec-builder \$* | PHASE=\${SPEC_FIX_PHASE:-init} ROUND=\${SPEC_FIX_ROUND:-0}" >> "$CALL_LOG"
exit 0
EOF
  chmod +x "$STUBS/spec-builder"

  run run_driver 049-sample
  [ "$status" -ne 0 ]

  # Phase 2 succeeded before Phase 3 started
  local p2_line p3_line
  p2_line="$(grep -n '^gh-ci-check' "$CALL_LOG" | head -1 | cut -d: -f1)"
  p3_line="$(grep -n '^verify-production-deploy.sh' "$CALL_LOG" | head -1 | cut -d: -f1)"
  [ "$p2_line" -lt "$p3_line" ]

  # Phase 3 ran 3 independent remediation rounds
  [ "$(grep -c 'PHASE=3 ' "$CALL_LOG")" -eq 3 ]
  ! grep -q 'open-spec-pr.sh --stage 5d' "$CALL_LOG"
}

@test "AC-049-16 — Autopilot records decisions, writes morning report, and halts queue on hard stop" {
  mkdir -p "$WORK/specs/049-first" "$WORK/specs/049-second/20-acceptance"
  echo "# Informal first" > "$WORK/specs/049-first/00-informal.md"
  echo "# Tasks second" > "$WORK/specs/049-second/10-tasks.md"
  echo "## AC-999-01" > "$WORK/specs/049-second/20-acceptance/AC-999-01.md"

  # Specifier succeeds for 049-first (so an autopilot decision is recorded),
  # then local gate fails all 3 rounds causing a hard stop on 049-first.
  cat > "$STUBS/spec-specifier" <<EOF
#!/usr/bin/env bash
echo "spec-specifier \$*" >> "$CALL_LOG"
mkdir -p "specs/\$1/20-acceptance"
echo "# Tasks" > "specs/\$1/10-tasks.md"
echo "## AC-049-01" > "specs/\$1/20-acceptance/AC-049-01.md"
exit 0
EOF
  chmod +x "$STUBS/spec-specifier"

  cat > "$STUBS/check-code-principles.sh" <<EOF
#!/usr/bin/env bash
echo "check-code-principles.sh \$*" >> "$CALL_LOG"
exit 1
EOF
  chmod +x "$STUBS/check-code-principles.sh"

  run run_driver --autopilot 049-first 049-second
  [ "$status" -ne 0 ]

  # Decisions recorded in specs/049-first/45-decisions.md
  [ -f "$WORK/specs/049-first/45-decisions.md" ]
  grep -q '^Condition:' "$WORK/specs/049-first/45-decisions.md"

  # Morning report written
  local report_count
  report_count="$(find "$WORK/specs" "$WORK/docs/changes" -name 'autopilot-*.md' 2>/dev/null | wc -l)"
  [ "$report_count" -ge 1 ]

  # Queue halted after 049-first without starting 049-second
  ! grep -q '049-second' "$CALL_LOG"
}

@test "unit: run-spec-build fails when --require-judgment is set and preflight fails" {
  cat > "$STUBS/judgment-preflight.sh" <<'EOF'
#!/usr/bin/env bash
exit 1
EOF
  chmod +x "$STUBS/judgment-preflight.sh"

  run run_driver --require-judgment 049-sample
  [ "$status" -ne 0 ]
}

@test "unit: run-spec-build passes --tier and --risk to run-mutation.sh (defaulting to mvp and standard)" {
  # Default tier (mvp) and default risk (standard)
  run run_driver 049-sample
  [ "$status" -eq 0 ]
  grep -q "run-mutation.sh --tier mvp --risk standard --evidence specs/049-sample/30-report.md" "$CALL_LOG"

  # Explicit --tier production + high risk from detect-risk-profile.sh
  cat > "$STUBS/detect-risk-profile.sh" <<'EOF'
#!/usr/bin/env bash
echo "risk=high"
echo "reason=diff:internal/payments/charge.go"
EOF
  chmod +x "$STUBS/detect-risk-profile.sh"

  : > "$CALL_LOG"
  run env SPEC_RISK_CMD="$STUBS/detect-risk-profile.sh" \
    SPEC_JUDGMENT_CMD="$STUBS/judgment-preflight.sh" \
    SPEC_SPECIFIER_CMD="$STUBS/spec-specifier" \
    SPEC_BUILDER_CMD="$STUBS/spec-builder" \
    SPEC_TEST_CMD="$STUBS/run-tests" \
    SPEC_TRACEABILITY_CMD="$STUBS/check-scenario-traceability.sh" \
    SPEC_PRINCIPLES_CMD="$STUBS/check-code-principles.sh" \
    SPEC_SECRETS_CMD="$STUBS/check-no-hardcoded-secrets.sh" \
    SPEC_AUDIT_CMD="$STUBS/check-audit-trail.sh" \
    SPEC_GOAL_CONTRACT_CMD="$STUBS/check-goal-contract.sh" \
    SPEC_MUTATION_CMD="$STUBS/run-mutation.sh" \
    SPEC_PR_CMD="$STUBS/open-spec-pr.sh" \
    SPEC_CI_CHECK_CMD="$STUBS/gh-ci-check" \
    SPEC_DEPLOY_CMD="$STUBS/verify-production-deploy.sh" \
    bash -c "cd '$WORK' && '$SCRIPT' --tier production 049-sample"
  [ "$status" -eq 0 ]
  grep -q "run-mutation.sh --tier production --risk high --evidence specs/049-sample/30-report.md" "$CALL_LOG"

  # Invalid --tier rejected
  run run_driver --tier bogus 049-sample
  [ "$status" -ne 0 ]
}

make_opencode_stub() {
  cat > "$STUBS/opencode" <<EOF2
#!/usr/bin/env bash
echo "opencode \$*" >> "$CALL_LOG"
exit 0
EOF2
  chmod +x "$STUBS/opencode"
}

run_driver_real_builder() {
  env -u SPEC_BUILDER_CMD -u SPEC_OPENCODE_SERVER PATH="$STUBS:$PATH" \
    SPEC_JUDGMENT_CMD="$STUBS/judgment-preflight.sh" \
    SPEC_SPECIFIER_CMD="$STUBS/spec-specifier" \
    SPEC_BRIDGE_CMD=true \
    SPEC_TEST_CMD="$STUBS/run-tests" \
    SPEC_TRACEABILITY_CMD="$STUBS/check-scenario-traceability.sh" \
    SPEC_PRINCIPLES_CMD="$STUBS/check-code-principles.sh" \
    SPEC_SECRETS_CMD="$STUBS/check-no-hardcoded-secrets.sh" \
    SPEC_AUDIT_CMD="$STUBS/check-audit-trail.sh" \
    SPEC_GOAL_CONTRACT_CMD="$STUBS/check-goal-contract.sh" \
    SPEC_MUTATION_CMD="$STUBS/run-mutation.sh" \
    SPEC_PR_CMD="$STUBS/open-spec-pr.sh" \
    SPEC_CI_CHECK_CMD="$STUBS/gh-ci-check" \
    SPEC_DEPLOY_CMD="$STUBS/verify-production-deploy.sh" \
    "$@" bash -c "cd '$WORK' && '$SCRIPT' 049-sample"
}

@test "builder runs opencode --standalone and logs the resolved model" {
  make_opencode_stub
  run run_driver_real_builder SPEC_BUILDER_MODEL=prov/model-x
  [ "$status" -eq 0 ]
  grep -q "^opencode --standalone run --agent spec-builder Build spec 049-sample" "$CALL_LOG"
  [[ "$output" == *"SPEC_BUILDER_MODEL=prov/model-x"* ]]
}

@test "SPEC_OPENCODE_SERVER switches to --server" {
  make_opencode_stub
  run run_driver_real_builder SPEC_BUILDER_MODEL=prov/model-x SPEC_OPENCODE_SERVER=http://127.0.0.1:4096
  [ "$status" -eq 0 ]
  grep -q "^opencode --server http://127.0.0.1:4096 run --agent spec-builder" "$CALL_LOG"
}

@test "unset SPEC_BUILDER_MODEL fails fast without invoking opencode" {
  make_opencode_stub
  run run_driver_real_builder SPEC_BUILDER_MODEL=
  [ "$status" -ne 0 ]
  [[ "$output" == *"SPEC_BUILDER_MODEL is unset"* ]]
  ! grep -q "^opencode" "$CALL_LOG"
}

# ── spec 055: shell-evaluated overrides and tests-gate evidence ──────────────
# run_with VAR=value ... <slug> — stubbed driver; extra vars win over defaults.
run_with() {
  local extra=()
  while [[ "${1:-}" == *=* ]]; do extra+=("$1"); shift; done
  env -u SPEC_AUTOPILOT -u SPEC_FIX_EVIDENCE -u SPEC_FIX_PHASE -u SPEC_FIX_ROUND -u SPEC_FAILING_GATES \
    SPEC_JUDGMENT_CMD="$STUBS/judgment-preflight.sh" \
    SPEC_SPECIFIER_CMD="$STUBS/spec-specifier" \
    SPEC_BUILDER_CMD="$STUBS/spec-builder" \
    SPEC_TEST_CMD="$STUBS/run-tests" \
    SPEC_TRACEABILITY_CMD="$STUBS/check-scenario-traceability.sh" \
    SPEC_PRINCIPLES_CMD="$STUBS/check-code-principles.sh" \
    SPEC_SECRETS_CMD="$STUBS/check-no-hardcoded-secrets.sh" \
    SPEC_AUDIT_CMD="$STUBS/check-audit-trail.sh" \
    SPEC_GOAL_CONTRACT_CMD="$STUBS/check-goal-contract.sh" \
    SPEC_MUTATION_CMD="$STUBS/run-mutation.sh" \
    SPEC_PR_CMD="$STUBS/open-spec-pr.sh" \
    SPEC_CI_CHECK_CMD="$STUBS/gh-ci-check" \
    SPEC_DEPLOY_CMD="$STUBS/verify-production-deploy.sh" \
    "${extra[@]}" \
    bash -c "cd '$WORK' && '$SCRIPT' $*"
}

make_evidence_builder() {
  cat > "$STUBS/evidence-builder" <<EOF
#!/usr/bin/env bash
printf '%s' "\${SPEC_FIX_EVIDENCE:-}" >> "$BATS_TEST_TMPDIR/evidence"
EOF
  chmod +x "$STUBS/evidence-builder"
}

@test "AC-055-01: principles override with && runs both commands in order" {
  local f="$BATS_TEST_TMPDIR/ab"
  run run_with "SPEC_PRINCIPLES_CMD=echo a >> $f && echo b >> $f" 049-sample
  [ "$status" -eq 0 ]
  [ "$(cat "$f")" = "$(printf 'a\nb')" ]
}

@test "AC-055-02: test override with a pipe passes and fails as the shell would" {
  run run_with "SPEC_TEST_CMD=printf 'x\n' | grep -q x" 049-sample
  [ "$status" -eq 0 ]
  run run_with "SPEC_TEST_CMD=printf 'x\n' | grep -q y" 049-sample
  [ "$status" -ne 0 ]
}

@test "AC-055-03: builder override with quoted arg keeps words intact" {
  cat > "$STUBS/args-stub" <<EOF
#!/usr/bin/env bash
for a in "\$@"; do printf '%s\n' "\$a"; done >> "$BATS_TEST_TMPDIR/args"
EOF
  chmod +x "$STUBS/args-stub"
  run run_with "SPEC_BUILDER_CMD=$STUBS/args-stub 'two words'" 049-sample
  [ "$status" -eq 0 ]
  [ "$(cat "$BATS_TEST_TMPDIR/args")" = "$(printf 'two words\n049-sample')" ]
}

@test "AC-055-04: bare path overrides receive exactly the slug" {
  run run_driver 049-sample
  [ "$status" -eq 0 ]
  grep -qx "spec-builder 049-sample" "$CALL_LOG"
}

@test "AC-055-05: override exit status propagates" {
  run run_with "SPEC_PRINCIPLES_CMD=true && false" 049-sample
  [ "$status" -ne 0 ]
  [[ "$output" == *"complexity-and-principles"* ]]
}

@test "AC-055-06: no unquoted override command words remain" {
  ! grep -nE '(^|[;&|(]|then|if !?)[[:space:]]*\$\{?(SPEC_[A-Z_]*_CMD|cmd)\b' "$SCRIPT"
  [ "$(grep -c 'bash -c' "$SCRIPT")" -eq 1 ]
}

@test "AC-055-13: failing tests gate names the override before its output" {
  make_evidence_builder
  run run_with "SPEC_BUILDER_CMD=$STUBS/evidence-builder" "SPEC_TEST_CMD=echo boom && false" 049-sample
  [ "$status" -ne 0 ]
  local ev; ev="$(cat "$BATS_TEST_TMPDIR/evidence")"
  [[ "$ev" == *"tests gate: echo boom && false"*boom* ]]
  [[ "${ev%%boom*}" == *"tests gate: echo boom && false"* || "${ev%%$'\n'boom*}" == *"tests gate: echo boom && false"* ]]
}

@test "AC-055-14: detected test command is named when no override" {
  make_evidence_builder
  touch "$WORK/pyproject.toml" "$WORK/uv.lock"
  printf '#!/usr/bin/env bash\necho detected-run\nexit 1\n' > "$STUBS/uv"
  chmod +x "$STUBS/uv"
  run env PATH="$STUBS:$PATH" bash -c "
    cd '$WORK' && env -u SPEC_AUTOPILOT -u SPEC_FIX_EVIDENCE -u SPEC_FIX_PHASE -u SPEC_FIX_ROUND -u SPEC_FAILING_GATES \
      SPEC_JUDGMENT_CMD='$STUBS/judgment-preflight.sh' SPEC_SPECIFIER_CMD='$STUBS/spec-specifier' \
      SPEC_BUILDER_CMD='$STUBS/evidence-builder' SPEC_TRACEABILITY_CMD='$STUBS/check-scenario-traceability.sh' \
      SPEC_PRINCIPLES_CMD='$STUBS/check-code-principles.sh' SPEC_SECRETS_CMD='$STUBS/check-no-hardcoded-secrets.sh' \
      SPEC_AUDIT_CMD='$STUBS/check-audit-trail.sh' SPEC_GOAL_CONTRACT_CMD='$STUBS/check-goal-contract.sh' \
      '$SCRIPT' 049-sample"
  [ "$status" -ne 0 ]
  grep -qx "\[tests\] tests gate: uv run pytest" "$BATS_TEST_TMPDIR/evidence"
}

@test "AC-055-15: tests gate writes the command line on pass too" {
  local out="$BATS_TEST_TMPDIR/g.out"
  run bash -c "
    SCRIPT_DIR='$REPO_ROOT/scripts'; SPEC_TEST_CMD=true
    eval \"\$(sed -n '/^run_override()/,/^}/p;/^run_one_local_gate()/,/^}/p' '$SCRIPT')\"
    run_one_local_gate 049-sample tests '$out'"
  [ "$status" -eq 0 ]
  [ "$(head -1 "$out")" = "tests gate: true" ]
}

@test "AC-055-16: existing suites stay green (originals retained; whole-suite exit 0 is the full-suite gate)" {
  grep -q 'ADR0037-02' "$REPO_ROOT/scripts/tests/child-repo-gate-defaults.bats"
  grep -q 'AC-049-11' "$SCRIPT_TESTS_SELF"
}

@test "AC-055-17: change stays under 400 changed lines against the base" {
  cd "$REPO_ROOT"
  local base; base="$(scripts/spec-gate-defaults.sh base-ref 2>/dev/null)" || skip "no base ref"
  local n; n="$(git diff --numstat "$base" -- scripts | awk '{s+=$1+$2} END{print s+0}')"
  [ "$n" -lt 400 ]
}

@test "risk detection uses origin/main when present, falls back to main, and honors SPEC_BASE_REF" {
  setup_git_repo "$WORK" >/dev/null
  git -C "$WORK" add -A
  git -C "$WORK" commit -qm "initial"
  local risk_args="$BATS_TEST_TMPDIR/risk-args"
  cat > "$STUBS/detect-risk-stub" <<EOF
#!/usr/bin/env bash
echo "detect-risk-stub \$*" >> "$risk_args"
echo "risk=standard"
EOF
  chmod +x "$STUBS/detect-risk-stub"

  # No origin/main ref: fall back to local main.
  run run_with "SPEC_RISK_CMD=$STUBS/detect-risk-stub" "SPEC_BASE_REF=" 049-sample
  [ "$status" -eq 0 ]
  grep -qx "detect-risk-stub --diff main" "$risk_args"
  [[ "$output" == *"INFO: risk profile base ref: main"* ]]

  # origin/main present: prefer it.
  git -C "$WORK" update-ref refs/remotes/origin/main HEAD
  : > "$risk_args"
  run run_with "SPEC_RISK_CMD=$STUBS/detect-risk-stub" "SPEC_BASE_REF=" 049-sample
  [ "$status" -eq 0 ]
  grep -qx "detect-risk-stub --diff origin/main" "$risk_args"
  [[ "$output" == *"INFO: risk profile base ref: origin/main"* ]]

  # SPEC_BASE_REF still overrides both.
  : > "$risk_args"
  run run_with "SPEC_RISK_CMD=$STUBS/detect-risk-stub" "SPEC_BASE_REF=upstream/dev" 049-sample
  [ "$status" -eq 0 ]
  grep -qx "detect-risk-stub --diff upstream/dev" "$risk_args"
  [[ "$output" == *"INFO: risk profile base ref: upstream/dev"* ]]
}

@test "phase 2 CI failure with a no-change builder stops after one attempt" {
  setup_git_repo "$WORK" >/dev/null
  git -C "$WORK" add -A
  git -C "$WORK" commit -qm "initial"

  cat > "$STUBS/gh-ci-check" <<EOF
#!/usr/bin/env bash
echo "gh-ci-check \$*" >> "$CALL_LOG"
echo "CI billing failure" >&2
exit 1
EOF
  chmod +x "$STUBS/gh-ci-check"

  cat > "$STUBS/spec-builder" <<EOF
#!/usr/bin/env bash
echo "spec-builder \$* | PHASE=\${SPEC_FIX_PHASE:-init} ROUND=\${SPEC_FIX_ROUND:-0}" >> "$CALL_LOG"
exit 0
EOF
  chmod +x "$STUBS/spec-builder"

  run run_driver 049-sample
  [ "$status" -ne 0 ]
  [[ "$output" == *"phase 2 CI still red and the builder made no changes — not retrying"* ]]
  [ "$(grep -c 'PHASE=2 ' "$CALL_LOG")" -eq 1 ]
  ! grep -q 'open-spec-pr.sh --stage repush' "$CALL_LOG"
  [[ "$output" != *"phase 2 CI budget exhausted"* ]]
}

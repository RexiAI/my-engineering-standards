#!/usr/bin/env bats
# open-spec-pr.bats — acceptance and unit tests for scripts/open-spec-pr.sh
# (specs/049-two-agent-spec-pipeline/20-acceptance/AC-049-02-open-spec-pr-script.md).

load test_helper
bats_require_minimum_version 1.5.0

SCRIPT="$REPO_ROOT/scripts/open-spec-pr.sh"

setup() {
  setup_tmpdir
  WORK="$BATS_TEST_TMPDIR/repo"
  REMOTE="$BATS_TEST_TMPDIR/remote.git"
  STUB_BIN="$BATS_TEST_TMPDIR/bin"
  mkdir -p "$WORK" "$STUB_BIN"
  git init --bare -q "$REMOTE"
  git -C "$WORK" init -q -b main
  git -C "$WORK" config user.name "Test Builder"
  git -C "$WORK" config user.email "builder@example.invalid"
  git -C "$WORK" remote add origin "$REMOTE"
  echo "init" > "$WORK/README.md"
  git -C "$WORK" add README.md
  git -C "$WORK" commit -qm "chore: initial commit"
  git -C "$WORK" push -qu origin main

  # Stub audit-trail, archive-spec, and gh for hermetic tests
  cat > "$STUB_BIN/audit-ok.sh" <<'EOF'
#!/usr/bin/env bash
echo "AUDIT_CALL $*" >> "${CALL_LOG:-/dev/null}"
exit 0
EOF
  chmod +x "$STUB_BIN/audit-ok.sh"

  cat > "$STUB_BIN/archive-ok.sh" <<'EOF'
#!/usr/bin/env bash
echo "ARCHIVE_CALL $*" >> "${CALL_LOG:-/dev/null}"
slug="$1"
mkdir -p docs/changes
echo "# Archived $slug" > "docs/changes/${slug}.md"
rm -rf "specs/${slug}"
exit 0
EOF
  chmod +x "$STUB_BIN/archive-ok.sh"

  cat > "$STUB_BIN/gh" <<'EOF'
#!/usr/bin/env bash
echo "GH_CALL $*" >> "${CALL_LOG:-/dev/null}"
echo "https://github.com/example/repo/pull/42"
exit 0
EOF
  chmod +x "$STUB_BIN/gh"
}

teardown() {
  teardown_tmpdir
}

setup_spec_fixture() {
  local slug="${1:-049-sample}"
  local branch="${2:-spec/$slug}"
  git -C "$WORK" checkout -qb "$branch"
  mkdir -p "$WORK/specs/$slug/20-acceptance"
  cat > "$WORK/specs/$slug/10-tasks.md" <<'EOF'
# 049 — Sample — Tasks

## Task 1: Add sample widget
Acceptance criteria:
- Widget works.

## Task 2: Add widget tests
Acceptance criteria:
- Tests pass.
EOF
  cat > "$WORK/specs/$slug/30-report.md" <<'EOF'
# Report

- traceability: PASS
- complexity-and-principles: PASS
- secrets: PASS
- full-test-suite: PASS

## Mutation testing
- Status: PASS
- Score: 92%
EOF
  cat > "$WORK/specs/$slug/40-deploy.md" <<'EOF'
# Deploy
Verdict: SKIPPED
EOF
  echo '{"slug":"049-sample"}' > "$WORK/runs.jsonl"
}

@test "AC-049-05 — Stage 5b dry-run validates preconditions and plans commits, push, and draft PR" {
  setup_spec_fixture "049-sample"
  local head_before
  head_before="$(git -C "$WORK" rev-parse HEAD)"

  run env \
    OPEN_SPEC_PR_AUDIT_CMD="$STUB_BIN/audit-ok.sh" \
    OPEN_SPEC_PR_GH_CMD="$STUB_BIN/gh" \
    GITHUB_TOKEN="stub-token" GH_TOKEN="stub-token" \
    bash -c "cd '$WORK' && '$SCRIPT' --stage 5b --dry-run 049-sample"
  [ "$status" -eq 0 ]
  [[ "$output" == *"Task 1"* ]]
  [[ "$output" == *"Task 2"* ]]
  [[ "$output" == *"git push"* ]]
  [[ "$output" == *"spec/049-sample"* ]]
  [[ "$output" == *"--draft"* ]]
  [[ "$output" == *"specs/049-sample/10-tasks.md"* ]]
  [[ "$output" == *"specs/049-sample/30-report.md"* ]]

  # Git history and remote refs unchanged
  [ "$(git -C "$WORK" rev-parse HEAD)" = "$head_before" ]
  run git -C "$REMOTE" show-ref --heads
  [[ "$output" != *"spec/049-sample"* ]]
}

@test "AC-049-06 — Stage 5d archives the spec and commits archive plus runs.jsonl" {
  setup_spec_fixture "049-sample"
  local log="$BATS_TEST_TMPDIR/calls.log"

  # Dry-run checks plan
  run env \
    CALL_LOG="$log" \
    OPEN_SPEC_PR_ARCHIVE_CMD="$STUB_BIN/archive-ok.sh" \
    GITHUB_TOKEN="stub-token" GH_TOKEN="stub-token" \
    bash -c "cd '$WORK' && '$SCRIPT' --stage 5d --dry-run 049-sample"
  [ "$status" -eq 0 ]
  [[ "$output" == *"archive-spec"* || "$output" == *"archive-ok.sh"* ]]
  [[ "$output" == *"runs.jsonl"* ]]
  [[ "$output" == *"spec/049-sample"* ]]

  # Real execution against stubbed local bare remote
  run env \
    CALL_LOG="$log" \
    OPEN_SPEC_PR_ARCHIVE_CMD="$STUB_BIN/archive-ok.sh" \
    GITHUB_TOKEN="stub-token" GH_TOKEN="stub-token" \
    bash -c "cd '$WORK' && '$SCRIPT' --stage 5d 049-sample"
  [ "$status" -eq 0 ]
  grep -q "ARCHIVE_CALL 049-sample" "$log"
  [ -f "$WORK/docs/changes/049-sample.md" ]
  [ ! -d "$WORK/specs/049-sample" ]
  run git -C "$WORK" show --stat --name-only HEAD
  [[ "$output" == *"docs/changes/049-sample.md"* ]]
  [[ "$output" == *"runs.jsonl"* ]]
  run git -C "$REMOTE" show-ref --heads
  [[ "$output" == *"refs/heads/spec/049-sample"* ]]
}

@test "AC-049-07 — Repush mode pushes a Phase 2 CI fix without creating a duplicate PR" {
  setup_spec_fixture "049-sample"
  local log="$BATS_TEST_TMPDIR/repush.log"
  echo "fix" > "$WORK/fix.txt"
  git -C "$WORK" add fix.txt
  git -C "$WORK" commit -qm "fix: phase 2 ci fix"

  run env \
    CALL_LOG="$log" \
    OPEN_SPEC_PR_GH_CMD="$STUB_BIN/gh" \
    GITHUB_TOKEN="stub-token" GH_TOKEN="stub-token" \
    bash -c "cd '$WORK' && '$SCRIPT' --stage repush --dry-run 049-sample"
  [ "$status" -eq 0 ]
  [[ "$output" == *"git push"* ]]
  [[ "$output" == *"spec/049-sample"* ]]
  [[ "$output" != *"gh pr create"* ]]
  [ ! -f "$log" ]
}

@test "AC-049-08 — Refuses main, master, or any non-spec/NNN-slug branch" {
  local br
  for br in main master feature/other; do
    if [ "$br" = "main" ]; then
      git -C "$WORK" checkout -q main
    else
      git -C "$WORK" checkout -qB "$br"
    fi
    local head_before
    head_before="$(git -C "$WORK" rev-parse HEAD)"

    run env \
      OPEN_SPEC_PR_AUDIT_CMD="$STUB_BIN/audit-ok.sh" \
      GITHUB_TOKEN="stub-token" GH_TOKEN="stub-token" \
      bash -c "cd '$WORK' && '$SCRIPT' --stage 5b 049-sample"
    [ "$status" -ne 0 ]
    [[ "$output" == *"branch"* ]]
    [ "$(git -C "$WORK" rev-parse HEAD)" = "$head_before" ]
  done
}

@test "AC-049-09 — Refuses missing or non-green 30-report.md or missing mutation evidence" {
  setup_spec_fixture "049-sample"
  local head_before
  head_before="$(git -C "$WORK" rev-parse HEAD)"

  # Case 1: missing 30-report.md
  rm -f "$WORK/specs/049-sample/30-report.md"
  run env OPEN_SPEC_PR_AUDIT_CMD="$STUB_BIN/audit-ok.sh" \
    GITHUB_TOKEN="stub-token" GH_TOKEN="stub-token" \
    bash -c "cd '$WORK' && '$SCRIPT' --stage 5b 049-sample"
  [ "$status" -ne 0 ]
  [[ "$output" == *"30-report.md"* ]]

  # Case 2: FAIL gate in 30-report.md
  cat > "$WORK/specs/049-sample/30-report.md" <<'EOF'
# Report
- traceability: FAIL
## Mutation testing
- Status: PASS
EOF
  run env OPEN_SPEC_PR_AUDIT_CMD="$STUB_BIN/audit-ok.sh" \
    GITHUB_TOKEN="stub-token" GH_TOKEN="stub-token" \
    bash -c "cd '$WORK' && '$SCRIPT' --stage 5b 049-sample"
  [ "$status" -ne 0 ]
  [[ "$output" == *"30-report.md"* || "$output" == *"FAIL"* ]]

  # Case 3: BLOCK in 30-report.md
  cat > "$WORK/specs/049-sample/30-report.md" <<'EOF'
# Report
- complexity: BLOCK
## Mutation testing
- Status: PASS
EOF
  run env OPEN_SPEC_PR_AUDIT_CMD="$STUB_BIN/audit-ok.sh" \
    GITHUB_TOKEN="stub-token" GH_TOKEN="stub-token" \
    bash -c "cd '$WORK' && '$SCRIPT' --stage 5b 049-sample"
  [ "$status" -ne 0 ]
  [[ "$output" == *"30-report.md"* || "$output" == *"BLOCK"* ]]

  # Case 4: missing ## Mutation testing block
  cat > "$WORK/specs/049-sample/30-report.md" <<'EOF'
# Report
- traceability: PASS
EOF
  run env OPEN_SPEC_PR_AUDIT_CMD="$STUB_BIN/audit-ok.sh" \
    GITHUB_TOKEN="stub-token" GH_TOKEN="stub-token" \
    bash -c "cd '$WORK' && '$SCRIPT' --stage 5b 049-sample"
  [ "$status" -ne 0 ]
  [[ "$output" == *"Mutation"* || "$output" == *"mutation"* ]]

  # Zero commits or pushes performed
  [ "$(git -C "$WORK" rev-parse HEAD)" = "$head_before" ]
}

@test "AC-049-10 — Enforces T3 prohibitions against force-push, merge, tag, and branch deletion" {
  setup_spec_fixture "049-sample"
  local flag
  for flag in --force -f --force-with-lease --merge --tag --delete-branch; do
    run env \
      OPEN_SPEC_PR_AUDIT_CMD="$STUB_BIN/audit-ok.sh" \
      GITHUB_TOKEN="stub-token" GH_TOKEN="stub-token" \
      bash -c "cd '$WORK' && '$SCRIPT' --stage 5b $flag 049-sample"
    [ "$status" -ne 0 ]
    [[ "$output" == *"T3"* ]]
  done

  # Static scan: no T3 execution paths in open-spec-pr.sh
  ! grep -qE 'git[[:space:]]+push[[:space:]]+.*(--force|-f\b|--force-with-lease)' "$SCRIPT"
  ! grep -qE 'git[[:space:]]+tag\b' "$SCRIPT"
  ! grep -qE 'gh[[:space:]]+pr[[:space:]]+merge\b' "$SCRIPT"
  ! grep -qE 'git[[:space:]]+branch[[:space:]]+-D\b' "$SCRIPT"
}

@test "unit: open-spec-pr rejects missing stage or unknown stage" {
  setup_spec_fixture "049-sample"
  run bash -c "cd '$WORK' && '$SCRIPT' 049-sample"
  [ "$status" -ne 0 ]
  run bash -c "cd '$WORK' && '$SCRIPT' --stage bogus 049-sample"
  [ "$status" -ne 0 ]
}

@test "unit: repush accepts an archived spec (docs/changes/<slug>.md) while 5b/5d still require 30-report.md" {
  setup_spec_fixture "049-sample"
  rm -rf "$WORK/specs/049-sample"
  mkdir -p "$WORK/docs/changes"
  echo "# 049 — Sample (Archived)" > "$WORK/docs/changes/049-sample.md"

  # repush succeeds when non-empty archive exists
  run env \
    GITHUB_TOKEN="stub-token" GH_TOKEN="stub-token" \
    bash -c "cd '$WORK' && '$SCRIPT' --stage repush --dry-run 049-sample"
  [ "$status" -eq 0 ]
  [[ "$output" == *"git push origin spec/049-sample"* ]]

  # 5b and 5d still strictly require specs/<slug>/30-report.md
  run env \
    OPEN_SPEC_PR_AUDIT_CMD="$STUB_BIN/audit-ok.sh" \
    GITHUB_TOKEN="stub-token" GH_TOKEN="stub-token" \
    bash -c "cd '$WORK' && '$SCRIPT' --stage 5b --dry-run 049-sample"
  [ "$status" -ne 0 ]
  [[ "$output" == *"30-report.md"* ]]

  run env \
    OPEN_SPEC_PR_ARCHIVE_CMD="$STUB_BIN/archive-ok.sh" \
    GITHUB_TOKEN="stub-token" GH_TOKEN="stub-token" \
    bash -c "cd '$WORK' && '$SCRIPT' --stage 5d --dry-run 049-sample"
  [ "$status" -ne 0 ]
  [[ "$output" == *"30-report.md"* ]]

  # repush rejects an empty archive file
  : > "$WORK/docs/changes/049-sample.md"
  run env \
    GITHUB_TOKEN="stub-token" GH_TOKEN="stub-token" \
    bash -c "cd '$WORK' && '$SCRIPT' --stage repush --dry-run 049-sample"
  [ "$status" -ne 0 ]
}

@test "unit: open-spec-pr runs the goal-contract gate for 12-goal specs" {
  setup_spec_fixture "049-sample"
  printf '# 12-goal.md\n' > "$WORK/specs/049-sample/12-goal.md"
  cat > "$STUB_BIN/goal-ok.sh" <<'EOS'
#!/usr/bin/env bash
echo "GOAL_CALL $*" >> "${CALL_LOG:-/dev/null}"
exit 0
EOS
  cat > "$STUB_BIN/goal-fail.sh" <<'EOS'
#!/usr/bin/env bash
echo "GOAL_FAIL_CALL $*" >> "${CALL_LOG:-/dev/null}"
echo "FAIL goal-contract violation" >&2
exit 1
EOS
  chmod +x "$STUB_BIN/goal-ok.sh" "$STUB_BIN/goal-fail.sh"
  local log="$BATS_TEST_TMPDIR/goal.log" head_before
  head_before="$(git -C "$WORK" rev-parse HEAD)"

  run env \
    CALL_LOG="$log" \
    OPEN_SPEC_PR_AUDIT_CMD="$STUB_BIN/audit-ok.sh" \
    OPEN_SPEC_PR_GOAL_CONTRACT_CMD="$STUB_BIN/goal-fail.sh" \
    OPEN_SPEC_PR_GH_CMD="$STUB_BIN/gh" \
    GITHUB_TOKEN="stub-token" GH_TOKEN="stub-token" \
    bash -c "cd '$WORK' && '$SCRIPT' --stage 5b --dry-run 049-sample"
  [ "$status" -ne 0 ]
  [[ "$output" == *"goal-contract gate failed"* ]]
  grep -q "GOAL_FAIL_CALL 049-sample" "$log"
  [ "$(git -C "$WORK" rev-parse HEAD)" = "$head_before" ]

  : > "$log"
  run env \
    CALL_LOG="$log" \
    OPEN_SPEC_PR_AUDIT_CMD="$STUB_BIN/audit-ok.sh" \
    OPEN_SPEC_PR_GOAL_CONTRACT_CMD="$STUB_BIN/goal-ok.sh" \
    OPEN_SPEC_PR_GH_CMD="$STUB_BIN/gh" \
    GITHUB_TOKEN="stub-token" GH_TOKEN="stub-token" \
    bash -c "cd '$WORK' && '$SCRIPT' --stage 5b --dry-run 049-sample"
  [ "$status" -eq 0 ]
  [[ "$output" == *"goal-ok.sh 049-sample"* ]]
  grep -q "GOAL_CALL 049-sample" "$log"

  rm -f "$WORK/specs/049-sample/12-goal.md"
  : > "$log"
  run env \
    CALL_LOG="$log" \
    OPEN_SPEC_PR_AUDIT_CMD="$STUB_BIN/audit-ok.sh" \
    OPEN_SPEC_PR_GOAL_CONTRACT_CMD="$STUB_BIN/goal-fail.sh" \
    GITHUB_TOKEN="stub-token" GH_TOKEN="stub-token" \
    bash -c "cd '$WORK' && '$SCRIPT' --stage 5b --dry-run 049-sample"
  [ "$status" -eq 0 ]
  ! grep -q 'GOAL_FAIL_CALL' "$log"
}

#!/usr/bin/env bats
# ac-047-harness-issues.bats — acceptance tests for spec 047 Task 8
# (specs/047-retire-extra-pipeline-agents/20-acceptance/AC-047-harness-issues.md).
# Unattended harness problems are appended deterministically, redacted, and
# linked from the morning report; a gate failure is never a harness issue.

load test_helper
bats_require_minimum_version 1.5.0

REC="$REPO_ROOT/scripts/record-harness-issue.sh"
REPORT="$REPO_ROOT/scripts/autopilot-report.sh"

setup() {
  setup_tmpdir
  SPECS="$TMPDIR_HELPER/specs"
  SPEC="$SPECS/900-harness"
  mkdir -p "$SPEC"
}

teardown() { teardown_tmpdir; }

@test "AC-047-33 — an issue appends one complete block and redacts secrets" {
  run bash "$REC" "$SPEC" --kind tool --task build --detail "gh missing"
  [ "$status" -eq 0 ]
  local file="$SPEC/35-harness-issues.md"
  [ -f "$file" ]
  grep -qF 'Kind: tool' "$file"
  grep -qF 'Task: build' "$file"
  grep -qF 'Detail: gh missing' "$file"
  grep -qE '^At: [0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$' "$file"

  # a second invocation appends without rewriting the first
  run bash "$REC" "$SPEC" --kind environment --task deploy --detail "preview URL missing"
  [ "$status" -eq 0 ]
  [ "$(grep -c '^## Harness issue$' "$file")" -eq 2 ]
  grep -qF 'Detail: gh missing' "$file"
  grep -qF 'Detail: preview URL missing' "$file"

  # one token, one *_KEY= assignment, one credential-bearing URL
  run bash "$REC" "$SPEC" --kind tool --task build \
    --detail 'token ghp_ABCDEFGHIJKLMNOPQRSTUVWXYZ012345 API_KEY=supersecret https://user:pass@example.com/private'
  [ "$status" -eq 0 ]
  grep -qF '[redacted]' "$file"
  ! grep -qF 'ghp_ABCDEFGHIJKLMNOPQRSTUVWXYZ012345' "$file"
  ! grep -qF 'supersecret' "$file"
  ! grep -qF 'user:pass' "$file"
}

@test "AC-047-34 — a gate failure is not a harness issue" {
  run --separate-stderr bash "$REC" "$SPEC" --kind gate --task build --detail "traceability failed"
  [ "$status" -eq 1 ]
  [ ! -f "$SPEC/35-harness-issues.md" ]
  [[ "$stderr" == *"gate"* ]]
  [[ "$stderr" == *"reported by the gate"* ]]

  # a detail matching a secret pattern is stored redacted, never raw
  run bash "$REC" "$SPEC" --kind tool --task build --detail "Authorization: Bearer abcDEF123456ghiJKL"
  [ "$status" -eq 0 ]
  grep -qF 'Bearer [redacted]' "$SPEC/35-harness-issues.md"
  ! grep -qF 'abcDEF123456ghiJKL' "$SPEC/35-harness-issues.md"
}

@test "AC-047-35 — invalid targets are refused" {
  run bash "$REC" "$SPECS/901-missing" --kind tool --task build --detail x
  [ "$status" -eq 2 ]
  [ ! -e "$SPECS/901-missing" ]

  # a slug containing a path segment or `..` writes nothing outside specs/
  run bash "$REC" "$SPEC/../900-harness" --kind tool --task build --detail x
  [ "$status" -eq 2 ]
  run bash "$REC" "$SPEC/deeper" --kind tool --task build --detail x
  [ "$status" -eq 2 ]
  [ ! -f "$SPEC/deeper/35-harness-issues.md" ]
}

@test "AC-047-36 — the morning report links the evidence and both surfaces wire it" {
  local root="$TMPDIR_HELPER/repo"
  mkdir -p "$root/specs/001-with" "$root/specs/002-without"
  : > "$root/specs/001-with/35-harness-issues.md"
  local manifest="$TMPDIR_HELPER/manifest.txt"
  printf '%s\n' \
    '001-with|pr|https://github.com/example/repo/pull/1|-|-' \
    '002-without|pr|https://github.com/example/repo/pull/2|-|-' > "$manifest"
  run bash "$REPORT" --root "$root" --date 2026-12-13 --manifest "$manifest"
  [ "$status" -eq 0 ]
  local out="$root/docs/changes/autopilot-2026-12-13.md"
  grep -qF 'Harness issues: specs/001-with/35-harness-issues.md' "$out"
  ! grep -qF 'Harness issues: specs/002-without/35-harness-issues.md' "$out"

  grep -qF 'scripts/record-harness-issue.sh' "$REPO_ROOT/commands/autopilot.md"
  grep -qF 'scripts/record-harness-issue.sh' "$REPO_ROOT/.agents/skills/autopilot/SKILL.md"
  ! grep -qiE 'harness issue is a (gate failure|pass)' "$REPO_ROOT/commands/autopilot.md"
}

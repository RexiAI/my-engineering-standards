#!/usr/bin/env bats
# ac-049-05-retire-capability-resolver-and-builder-denies.bats — acceptance tests for spec 049 Task 5
# (specs/049-two-agent-spec-pipeline/20-acceptance/AC-049-05-retire-capability-resolver-and-builder-denies.md).

load test_helper
bats_require_minimum_version 1.5.0

@test "AC-049-20 — Capability-resolver script, check, and config are removed and unreferenced" {
  [ ! -e "$REPO_ROOT/scripts/resolve-pipeline-mode.sh" ]
  [ ! -e "$REPO_ROOT/scripts/check-capability-env.sh" ]
  [ ! -e "$REPO_ROOT/config/capability.local.env.example" ]
  [ ! -e "$REPO_ROOT/docs/spec-pipeline/harness-modes.md" ]

  local target
  for target in \
    "$REPO_ROOT/.github/workflows/self-ci.yml" \
    "$REPO_ROOT/commands" \
    "$REPO_ROOT/.agents/skills" \
    "$REPO_ROOT/agents" \
    "$REPO_ROOT/docs/SPEC_PIPELINE.md"; do
    ! grep -rnE 'resolve-pipeline-mode\.sh|check-capability-env\.sh' "$target" || {
      echo "$target still references capability resolver" >&2
      return 1
    }
  done
}

@test "AC-049-21 — spec-builder edit deny list protects open-spec-pr.sh and run-spec-build.sh" {
  local builder="$REPO_ROOT/agents/spec-builder.md"
  local oc="$REPO_ROOT/opencode.json"
  local guard="$REPO_ROOT/scripts/antigravity-pretool-guard.sh"

  # 1. agents/spec-builder.md
  grep -q '"scripts/open-spec-pr.sh": deny' "$builder"
  grep -q '"scripts/run-spec-build.sh": deny' "$builder"
  grep -q '"specs/\*/00-informal.md": deny' "$builder"
  grep -q '"specs/\*/20-acceptance/\*\*": deny' "$builder"
  grep -q '"scripts/check-\*.sh": deny' "$builder"
  grep -q '"runs.jsonl": deny' "$builder"
  grep -q '"specs/\*/45-decisions.md": deny' "$builder"

  # 2. opencode.json
  grep -q '"scripts/open-spec-pr.sh": "deny"' "$oc"
  grep -q '"scripts/run-spec-build.sh": "deny"' "$oc"
  grep -q '"specs/\*/00-informal.md": "deny"' "$oc"
  grep -q '"specs/\*/20-acceptance/\*\*": "deny"' "$oc"
  grep -q '"scripts/check-\*.sh": "deny"' "$oc"
  grep -q '"runs.jsonl": "deny"' "$oc"
  grep -q '"specs/\*/45-decisions.md": "deny"' "$oc"

  # 3. scripts/antigravity-pretool-guard.sh
  grep -q 'open-spec-pr' "$guard"
  grep -q 'run-spec-build' "$guard"
}

@test "AC-049-22 — agents/spec-builder.md reflects the 2-agent pipeline within the line cap" {
  local builder="$REPO_ROOT/agents/spec-builder.md"
  local lines
  lines="$(wc -l < "$builder")"
  [ "$lines" -le 120 ]

  run bash "$REPO_ROOT/scripts/check-agent-line-cap.sh"
  [ "$status" -eq 0 ]

  ! grep -qE 'spec-verifier|25-verification\.md|spec-pr-opener' "$builder"
  grep -q 'scripts/open-spec-pr.sh' "$builder"
}

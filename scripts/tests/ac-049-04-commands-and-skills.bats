#!/usr/bin/env bats
# ac-049-04-commands-and-skills.bats — acceptance tests for spec 049 Task 4
# (specs/049-two-agent-spec-pipeline/20-acceptance/AC-049-04-commands-and-skills.md).

load test_helper
bats_require_minimum_version 1.5.0

@test "AC-049-17 — /spec command and skill invoke spec-specifier directly" {
  local cmd="$REPO_ROOT/commands/spec.md"
  local skill="$REPO_ROOT/.agents/skills/spec/SKILL.md"

  ! grep -q 'agent:[[:space:]]*spec-pipeline' "$cmd"

  local f
  for f in "$cmd" "$skill"; do
    grep -q 'scripts/judgment-preflight.sh' "$f"
    grep -q 'scripts/autopilot-trigger.sh' "$f"
    grep -q '00-informal.md' "$f"
    grep -q 'spec-specifier' "$f"
    ! grep -qE '(^|[^/])spec-pipeline([^/]|$)|spec-verifier|spec-pr-opener' "$f"
  done
}

@test "AC-049-18 — /build and /autopilot commands and skills delegate to scripts/run-spec-build.sh" {
  local f
  for f in \
    "$REPO_ROOT/commands/build.md" \
    "$REPO_ROOT/.agents/skills/build/SKILL.md" \
    "$REPO_ROOT/commands/autopilot.md" \
    "$REPO_ROOT/.agents/skills/autopilot/SKILL.md"; do
    ! grep -qE '(^|[^/])spec-pipeline([^/]|$)|spec-verifier|spec-pr-opener|resolve-pipeline-mode\.sh' "$f" || {
      echo "$f still references retired agent or resolve-pipeline-mode.sh" >&2
      return 1
    }
    grep -q 'scripts/run-spec-build.sh' "$f" || {
      echo "$f missing scripts/run-spec-build.sh" >&2
      return 1
    }
  done
  grep -q 'spec-builder' "$REPO_ROOT/commands/build.md"
  grep -q 'spec-builder' "$REPO_ROOT/.agents/skills/build/SKILL.md"
}

@test "AC-049-19 — /autopilot preserves empty-args usage and queue halt contract" {
  local f
  for f in "$REPO_ROOT/commands/autopilot.md" "$REPO_ROOT/.agents/skills/autopilot/SKILL.md"; do
    grep -q 'usage: /autopilot <slug> \[<slug> \.\.\.\]' "$f"
    grep -q 'scripts/autopilot-preflight.sh' "$f"
    grep -q 'scripts/autopilot-decisions.sh' "$f"
    grep -q 'scripts/autopilot-report.sh' "$f"
    grep -qi 'first hard stop' "$f"
  done
}

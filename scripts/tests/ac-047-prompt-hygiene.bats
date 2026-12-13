#!/usr/bin/env bats
# ac-047-prompt-hygiene.bats — acceptance tests for spec 047 Task 7
# (specs/047-retire-extra-pipeline-agents/20-acceptance/AC-047-prompt-hygiene.md).
# Build-time prompts carry goal, reasons, completion criteria, and gate ids —
# no uppercase booster tokens and no unbounded "until green" ritual.

load test_helper
bats_require_minimum_version 1.5.0

FILES=(
  "$REPO_ROOT/agents/spec-builder.md"
  "$REPO_ROOT/agents/spec-verifier.md"
  "$REPO_ROOT/commands/build.md"
  "$REPO_ROOT/.agents/skills/build/SKILL.md"
)

setup() { setup_tmpdir; }
teardown() { teardown_tmpdir; }

# heading_line <file> <heading> — line number of `# <heading>` or `## <heading>`.
heading_line() {
  grep -nE "^#{1,2} $2$" "$1" | head -1 | cut -d: -f1
}

# gates_section <file> — the body of the Gates heading.
gates_section() {
  awk '/^#{1,2} Gates$/{f=1;next} f && /^#{1,2} /{exit} f' "$1"
}

@test "AC-047-29 — build-time prompts carry no booster tokens" {
  local f
  for f in "${FILES[@]}"; do
    ! grep -qE '\b(IMPORTANT|CRITICAL|MUST|ALWAYS|REQUIRED|YOU MUST|UNDER NO CIRCUMSTANCES)\b' "$f" || {
      echo "$f contains a booster token" >&2
      return 1
    }
  done
}

@test "AC-047-30 — every prompt states goal, reasons, completion criteria, and gates" {
  local f h goal proc
  for f in "${FILES[@]}"; do
    for h in Goal Why 'Completion criteria' Gates; do
      [ -n "$(heading_line "$f" "$h")" ] || { echo "$f missing heading: $h" >&2; return 1; }
    done
    goal="$(heading_line "$f" Goal)"
    proc="$(grep -nE '^#{1,2} Procedure$|^[0-9]+\. |Before starting' "$f" | head -1 | cut -d: -f1)"
    [ -n "$proc" ] || { echo "$f has no procedure line" >&2; return 1; }
    [ "$goal" -lt "$proc" ] || { echo "$f states procedure before goal" >&2; return 1; }
  done
}

@test "AC-047-31 — gate ids are listed, gate execution is not duplicated" {
  local f gates
  for f in "${FILES[@]}"; do
    gates="$(gates_section "$f")"
    [ -n "$gates" ] || { echo "$f has an empty Gates section" >&2; return 1; }
    printf '%s\n' "$gates" | grep -q 'traceability'
    printf '%s\n' "$gates" | grep -q 'mutation\|audit-trail'
    printf '%s\n' "$gates" | grep -q 'scripts/record-gate-run.sh'
    ! printf '%s\n' "$gates" | grep -qE 'bash scripts/check-|\./scripts/check-' || {
      echo "$f Gates section invokes a gate directly" >&2
      return 1
    }
  done
}

@test "AC-047-32 — remediation is bounded, never until green" {
  local f
  for f in "${FILES[@]}"; do
    ! grep -qE 're-run until green|run until it passes|until green' "$f" || {
      echo "$f contains unbounded re-run phrasing" >&2
      return 1
    }
    grep -qE 'max-3|max 3|at most \*\*3\*\*|\*\*3\*\* attempts|after 3' "$f" || {
      echo "$f does not name the max-3 budget" >&2
      return 1
    }
    grep -qiE 'escalat|stop the pipeline|escalation' "$f" || {
      echo "$f does not route a repeated failure to escalation" >&2
      return 1
    }
  done
}

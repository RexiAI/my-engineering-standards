#!/bin/bash
# check-remediation-budget.sh — Verify the bounded remediation budget is
# documented in docs/SPEC_PIPELINE.md and encoded in the pipeline's prompts
# and orchestrator (spec 008).
#
# The pipeline's gate-failure loops are capped: max 3 fix attempts per phase,
# three independent phases (pre-PR, post-PR CI, and deploy verification — spec
# 031 adds the third), with exhaustion stopping the
# pipeline and escalating to the human. This spec changes markdown prompts
# and docs only, so the check script is the test carrier — grep-based content
# assertions over the files the spec touches, so
# scripts/check-scenario-traceability.sh can resolve every AC-008-NN scenario
# to a real test.
#
# Checks (specs/008-remediation-budget/20-acceptance/):
#   1. docs/SPEC_PIPELINE.md documents both phases, max-3 budgets, the
#      independent-counter rule, exhaustion behavior, scoped re-verification,
#      the 30-report.md record, and the carve-out reconciliation (AC-008-01)
#   2. agents/spec-verifier.md encodes the per-phase cap, scoped
#      re-verification, and the attempt-index/phase record (AC-008-02)
#   3. agents/spec-builder.md encodes the re-fix cap, its no-push
#      frontmatter, and no open-ended re-run phrasing (AC-008-03)
#   4. commands/build.md and agents/spec-pipeline.md run a bounded phase-1
#      loop, stop on the 3rd BLOCK with the escalation payload, still gate
#      stage-5 on a Verifier PASS, and only acknowledge phase 2 (AC-008-04)
#   5. agents/spec-builder.md carries the remediation record into 30-report.md,
#      carried forward not invented (AC-008-05)
#   6. .github/workflows/self-ci.yml runs this script, and this script is
#      executable (AC-008-01 wiring + AC-008-04 no-new-infra)
#
# Usage:
#   scripts/check-remediation-budget.sh [ROOT_DIR]
#   ROOT_DIR defaults to the current directory (repo root when run from CI).
#
# Exit codes:
#   0 — every check passes
#   1 — one or more required strings are missing or a forbidden string appears
#
# Standards reference:
#   docs/SPEC_PIPELINE.md §Remediation budget
#   specs/008-remediation-budget/20-acceptance/ (AC-008-01 … AC-008-05)
set -euo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
NC='\033[0m'

VIOLATIONS=0
ROOT_DIR="${1:-.}"

fail() { echo -e "${RED}FAIL${NC} $*"; VIOLATIONS=$((VIOLATIONS + 1)); }
pass() { echo -e "${GREEN}PASS${NC} $*"; }

echo "Checking remediation budget encoding in: $ROOT_DIR"
echo ""

PIPELINE_DOC="$ROOT_DIR/docs/SPEC_PIPELINE.md"
DRIVER="$ROOT_DIR/scripts/run-spec-build.sh"
BUILDER="$ROOT_DIR/agents/spec-builder.md"
BUILD_CMD="$ROOT_DIR/commands/build.md"
PR_SCRIPT="$ROOT_DIR/scripts/open-spec-pr.sh"
SELF_CI="$ROOT_DIR/.github/workflows/self-ci.yml"

# collapse_whitespace <file>
# Collapse the file's whitespace runs (including newlines) to single spaces,
# so assertions hold regardless of where markdown wraps lines.
collapse_whitespace() {
  tr '\n' ' ' < "$1" | sed 's/[[:space:]]\+/ /g' 2>/dev/null || true
}

# assert_contains <AC-ID> <description> <string> <file>
assert_contains() {
  local id="$1" desc="$2" needle="$3" file="$4"
  if printf '%s' "$(collapse_whitespace "$file")" | grep -qF -- "$needle"; then
    pass "$id: $desc"
  else
    fail "$id: $desc — missing string '$needle' in $file"
  fi
}

# assert_absent <AC-ID> <description> <string> <file>
assert_absent() {
  local id="$1" desc="$2" needle="$3" file="$4"
  if printf '%s' "$(collapse_whitespace "$file")" | grep -qF -- "$needle"; then
    fail "$id: $desc — forbidden string '$needle' present in $file"
  else
    pass "$id: $desc"
  fi
}

# require_file <AC-ID> <description> <file>
# Marks a violation when an input file is missing and skips the check's
# assertions — every check still reports, nothing aborts early.
require_file() {
  if [ -f "$3" ]; then
    return 0
  fi
  fail "$1: $2"
  return 1
}

# ── Check 1: docs/SPEC_PIPELINE.md remediation-budget section (AC-008-01) ─────
echo "── Check 1: docs/SPEC_PIPELINE.md (AC-008-01) ──"
if require_file "AC-008-01" "docs/SPEC_PIPELINE.md missing" "$PIPELINE_DOC"; then
  assert_contains "AC-008-01" "remediation-budget section present" "## Remediation budget" "$PIPELINE_DOC"
  assert_contains "AC-008-01" "Phase 1 — Pre-PR loop named" "Phase 1 — Pre-PR loop" "$PIPELINE_DOC"
  assert_contains "AC-008-01" "gate failure hands back to the builder" "back to \`spec-builder\`" "$PIPELINE_DOC"
  assert_contains "AC-008-01" "Phase 1 budget is max 3" "Phase 1 budget is **max 3**" "$PIPELINE_DOC"
  assert_contains "AC-008-01" "Phase 2 — Post-PR loop named" "Phase 2 — Post-PR loop" "$PIPELINE_DOC"
  assert_contains "AC-008-01" "Phase 2 budget is max 3" "budget is **max 3**" "$PIPELINE_DOC"
  assert_contains "AC-008-01" "Phase 2 counter independent of Phase 1" "independent of **Phase 1**" "$PIPELINE_DOC"
  assert_contains "AC-008-01" "exhaustion stops the pipeline" "Exhausting any budget stops the pipeline" "$PIPELINE_DOC"
  assert_contains "AC-008-01" "emits failing gate IDs and last evidence" "failing gate IDs and the last evidence" "$PIPELINE_DOC"
  assert_contains "AC-008-01" "escalates to the human" "escalates to the human" "$PIPELINE_DOC"
  assert_contains "AC-008-01" "forbidden phrasing verbatim (AC-003)" "re-run until green is forbidden phrasing" "$PIPELINE_DOC"
  assert_contains "AC-008-01" "re-runs only the failing gates" "re-runs only the failing gates" "$PIPELINE_DOC"
  assert_contains "AC-008-01" "30-report.md records phase and attempt count (AC-004)" "records which phase and attempt count each failure was resolved at" "$PIPELINE_DOC"
  assert_contains "AC-008-01" "reconciles with the carve-out halt rule" "triggers remediation up to the cap" "$PIPELINE_DOC"
  assert_contains "AC-008-01" "post-exhaustion stop is the halt" "post-exhaustion stop is the halt" "$PIPELINE_DOC"
  # Phase-2 policy only: the section must not describe CI-query/log mechanics.
  SECTION="$(awk '/^## Remediation budget/{f=1;next} /^## /{f=0} f' "$PIPELINE_DOC")"
  if printf '%s\n' "$SECTION" | grep -q 'curl'; then
    fail "AC-008-01: section must not describe CI-query mechanics — contains 'curl'"
  else
    pass "AC-008-01: section describes no CI-query mechanics (no 'curl')"
  fi
  if printf '%s\n' "$SECTION" | grep -q 'gh run'; then
    fail "AC-008-01: section must not describe CI-query mechanics — contains 'gh run'"
  else
    pass "AC-008-01: section describes no CI-query mechanics (no 'gh run')"
  fi
fi
echo ""

# ── Check 2: scripts/run-spec-build.sh bounded loops (AC-008-02) ─────────────
echo "── Check 2: scripts/run-spec-build.sh (AC-008-02) ──"
if require_file "AC-008-02" "scripts/run-spec-build.sh missing" "$DRIVER"; then
  assert_contains "AC-008-02" "driver caps remediation rounds at 3" 'while [ "$round" -le 3 ]' "$DRIVER"
  assert_contains "AC-008-02" "driver reports phase 1 budget exhausted" "phase 1 budget exhausted" "$DRIVER"
  assert_contains "AC-008-02" "driver reports phase 2 budget exhausted" "phase 2 CI budget exhausted" "$DRIVER"
  assert_contains "AC-008-02" "driver reports phase 3 budget exhausted" "phase 3 deploy budget exhausted" "$DRIVER"
  assert_absent  "AC-008-02" "no open-ended re-run phrasing" "re-run until green" "$DRIVER"
fi
echo ""

# ── Check 3: agents/spec-builder.md (AC-008-03) ───────────────────────────
echo "── Check 3: builder re-fix cap (AC-008-03) ──"
if require_file "AC-008-03" "agents/spec-builder.md missing" "$BUILDER"; then
  assert_contains "AC-008-03" "Builder stops re-fixing after 3 attempts per phase" "stop re-fixing after **3** attempts per phase" "$BUILDER"
  assert_contains "AC-008-03" "Builder does not accept a 4th re-fix" "do not accept a 4th re-fix" "$BUILDER"
  assert_contains "AC-008-03" "Builder hands back with failing gate IDs and last evidence" "failing gate IDs and the last evidence" "$BUILDER"
  assert_contains "AC-008-03" "Builder frontmatter denies pushes" '"git push*": deny' "$BUILDER"
  assert_contains "AC-008-03" "Builder still forbids commit/push" "Do not commit or push" "$BUILDER"
  assert_absent  "AC-008-03" "Builder: no open-ended re-run phrasing" "re-run until green" "$BUILDER"
fi
echo ""

# ── Check 4: commands/build.md + scripts/open-spec-pr.sh (AC-008-04) ──────────
echo "── Check 4: driver + /build command (AC-008-04) ──"
if require_file "AC-008-04" "commands/build.md missing" "$BUILD_CMD"; then
  assert_contains "AC-008-04" "build.md: delegates to scripts/run-spec-build.sh" "scripts/run-spec-build.sh" "$BUILD_CMD"
  assert_contains "AC-008-04" "build.md: routes PR ops to scripts/open-spec-pr.sh" "scripts/open-spec-pr.sh" "$BUILD_CMD"
  assert_contains "AC-008-04" "build.md: names independent max-3 budgets" "independent max-3" "$BUILD_CMD"
  assert_contains "AC-008-04" "build.md: escalates to the human" "escalate to the human" "$BUILD_CMD"
  assert_contains "AC-008-04" "build.md: never attempts a 4th round" "4th round" "$BUILD_CMD"
  assert_absent  "AC-008-04" "build.md: no open-ended re-run phrasing" "re-run until green" "$BUILD_CMD"
  assert_absent  "AC-008-04" "build.md: no CI-query mechanics" "gh run" "$BUILD_CMD"
fi
if require_file "AC-008-04" "scripts/open-spec-pr.sh missing" "$PR_SCRIPT"; then
  assert_absent  "AC-008-04" "open-spec-pr.sh: no open-ended re-run phrasing" "re-run until green" "$PR_SCRIPT"
fi
echo ""

# ── Check 5: agents/spec-builder.md report (AC-008-05) ──────────────────────
echo "── Check 5: builder report (AC-008-05) ──"
if require_file "AC-008-05" "agents/spec-builder.md missing" "$BUILDER"; then
  assert_contains "AC-008-05" "Report section requires a remediation record" "remediation record" "$BUILDER"
  assert_contains "AC-008-05" "record states phase and attempt count" "the phase (1, 2, or 3) and the attempt count" "$BUILDER"
  assert_contains "AC-008-05" "record states none when no remediation occurred" "\`none\` when no remediation occurred" "$BUILDER"
  assert_contains "AC-008-05" "not invented or guessed" "never guessed or invented" "$BUILDER"
  assert_contains "AC-008-05" "complexity summary kept" "complexity summary" "$BUILDER"
  assert_contains "AC-008-05" "final test status kept" "final test status" "$BUILDER"
  assert_contains "AC-008-05" "mutation block written by the script only" "\`## Mutation testing\` block" "$BUILDER"
  assert_contains "AC-008-05" "frontmatter denies commits and pushes" '"git push*": deny' "$BUILDER"
  assert_contains "AC-008-05" "never opens a PR" "open the PR" "$BUILDER"
fi
echo ""

# ── Check 6: self-ci wiring + executable (AC-008-01 wiring, AC-008-04) ────────
echo "── Check 6: self-ci wiring (AC-008-01, AC-008-04) ──"
if [ -f "$SELF_CI" ] && grep -qF 'check-remediation-budget.sh' "$SELF_CI"; then
  pass "AC-008-01/AC-008-04: .github/workflows/self-ci.yml runs check-remediation-budget.sh"
else
  fail "AC-008-01/AC-008-04: .github/workflows/self-ci.yml does not run check-remediation-budget.sh"
fi
if [ -x "$ROOT_DIR/scripts/check-remediation-budget.sh" ]; then
  pass "AC-008-04: scripts/check-remediation-budget.sh exists and is executable"
else
  fail "AC-008-04: scripts/check-remediation-budget.sh is missing or not executable"
fi

echo ""

# ── Summary ───────────────────────────────────────────────────────────────────
if [ "$VIOLATIONS" -gt 0 ]; then
  echo -e "${RED}✘ Remediation budget check: $VIOLATIONS violation(s). Fix before merging.${NC}"
  echo "  Reference: docs/SPEC_PIPELINE.md §Remediation budget"
  exit 1
else
  echo -e "${GREEN}✔ Remediation budget check: every check passed.${NC}"
fi

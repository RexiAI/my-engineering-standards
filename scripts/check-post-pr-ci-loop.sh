#!/bin/bash
# check-post-pr-ci-loop.sh — Verify the phase-2 post-PR CI check-and-remediate
# loop is wired into the spec pipeline's prompts and docs (spec 014).
#
# Spec 014 is a prompts/docs-only spec: it edits agents/spec-*.md,
# commands/build.md, and docs/spec-pipeline/post-pr-loops.md, and adds no new
# agent and no new CI infrastructure. This script is the test carrier for its
# acceptance scenarios — every AC-014-* scenario ID below is asserted as file
# content, which is exactly what scripts/check-scenario-traceability.sh greps
# for. The repo has no JVM/Go/Node test stack; the shipped check script is the
# established carrier (same pattern as check-orchestration.sh).
#
# Checks, per task:
#   Task 1 (AC-014-01) — docs/spec-pipeline/post-pr-loops.md names the exact CI
#     query, the repo's Self CI workflow, the log read, the max-3 /
#     independent-counter bounds, the exhaustion escalation, and the 008
#     ordering dependency.
#   Task 2 (AC-014-02) — agents/spec-verifier.md runs the post-PR CI check and
#     records the verdict per check and per round in 25-verification.md.
#   Task 3 (AC-014-03) — agents/spec-builder.md gets the bounded
#     fix-from-CI-error mode (the retired Coder/Refactorer roles merged into it).
#   Task 4 (AC-014-04) — commands/build.md and agents/spec-pipeline.md bound the
#     phase-2 loop (orchestrator-owned counter, max 3).
#   Task 5 (AC-014-05) — agents/spec-pr-opener.md gets the fix-round re-push mode.
#
# Note on the negative assertions: spec 008's budget policy bans "re-run until
# green" and any equivalent open-ended re-run instruction, and 014 extends that
# to the phase-2 loop. The banned phrase is therefore deliberately present in
# this script (as the grep pattern) but must be absent from the prompts/docs it
# checks — those files are the assertion targets, this script is not.
#
# Usage:
#   scripts/check-post-pr-ci-loop.sh [ROOT]
#   ROOT defaults to the repo root (parent of scripts/). Pass a scratch
#   directory to check an isolated docs/ + agents/ + commands/ tree.
#
# Exit codes:
#   0 — every assertion holds
#   1 — at least one assertion failed; each prints FAIL <scenario-id>
#
# Standards reference:
#   docs/spec-pipeline/post-pr-loops.md §Post-PR CI check-and-remediate loop (phase 2) (spec 014)
set -euo pipefail

ROOT="${1:-}"
if [ -z "$ROOT" ]; then
  SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  ROOT="$(dirname "$SCRIPT_DIR")"
fi
ROOT="$(cd "$ROOT" && pwd)"

DOCS="$ROOT/docs/spec-pipeline/post-pr-loops.md"
BUILDER="$ROOT/agents/spec-builder.md"
BUILD="$ROOT/commands/build.md"
DRIVER="$ROOT/scripts/run-spec-build.sh"
PR_SCRIPT="$ROOT/scripts/open-spec-pr.sh"

DOCS_HEADING='## Post-PR CI check-and-remediate loop (phase 2)'

# Open-ended re-run phrasing banned by spec 008's budget policy and extended to
# the phase-2 loop by 014: "re-run until green" and any instruction to keep
# re-running until the checks pass.
BANNED='until green|until the checks pass|until all checks pass|until they pass'

FAILED=0

pass() { echo -e "\033[0;32mPASS\033[0m $*"; }
fail() { echo -e "\033[0;31mFAIL\033[0m $*"; FAILED=$((FAILED + 1)); }

# Extract a section: from the line exactly equal to <heading> to the next `## `.
section() { # section <file> <heading>
  local f="$1" h="$2"
  awk -v h="$h" '$0==h{f=1;next} /^## /{if(f)exit} f' "$f"
}

frontmatter() { # frontmatter <file>
  awk 'NR==1 && $0=="---"{f=1;next} f && $0=="---"{exit} f' "$1"
}

# NOTE: here-strings, not pipes — with `set -o pipefail`, `grep -q` exits on an
# early match, the upstream `printf` gets SIGPIPE, and the pipeline then reports
# failure for a pattern that IS present (a real flake this script hit).
str_contains() { # str_contains <id> <label> <haystack> <literal>
  local id="$1" label="$2" hay="$3" pat="$4"
  if grep -qF -- "$pat" <<< "$hay"; then
    pass "$id — '$pat' present in $label"
  else
    fail "$id — expected '$pat' in $label"
  fi
}

str_absent() { # str_absent <id> <label> <haystack> <extended-regex>
  local id="$1" label="$2" hay="$3" re="$4"
  if grep -qE -- "$re" <<< "$hay"; then
    fail "$id — forbidden pattern '$re' present in $label"
  else
    pass "$id — no '$re' in $label"
  fi
}

# File variants delegate to the string variants; the relative path is the label.
contains() { # contains <id> <file> <literal>
  local id="$1" f="$2" pat="$3"
  str_contains "$id" "${f#"$ROOT"/}" "$(cat "$f")" "$pat"
}

absent() { # absent <id> <file> <extended-regex>
  local id="$1" f="$2" re="$3"
  str_absent "$id" "${f#"$ROOT"/}" "$(cat "$f")" "$re"
}

# ── Task 1 — docs/spec-pipeline/post-pr-loops.md (AC-014-01) ─────────────────
DOCS_P2="$(section "$DOCS" "$DOCS_HEADING")"

echo "Task 1 — docs/spec-pipeline/post-pr-loops.md post-PR CI loop documentation..."
# AC-014-01-01 — the exact CI query is named, and the bucket field is the
# PASS/FAIL parse rule
str_contains AC-014-01-01 "$DOCS_HEADING" "$DOCS_P2" \
  'gh pr checks <PR_NUMBER> --json name,state,bucket,workflow,link'
str_contains AC-014-01-01 "$DOCS_HEADING" "$DOCS_P2" 'PASS/FAIL parse rule'
# AC-014-01-02 — the CI platform and workflow are grounded in this repo
str_contains AC-014-01-02 "$DOCS_HEADING" "$DOCS_P2" 'GitHub Actions'
str_contains AC-014-01-02 "$DOCS_HEADING" "$DOCS_P2" 'Self CI'
str_contains AC-014-01-02 "$DOCS_HEADING" "$DOCS_P2" '.github/workflows/self-ci.yml'
str_absent  AC-014-01-02 "$DOCS_HEADING" "$DOCS_P2" \
  'GitLab|CircleCI|Travis|Jenkins|Azure Pipelines|Bitbucket|GitHub Enterprise'
# AC-014-01-03 — pending checks are polled, not misread
str_contains AC-014-01-03 "$DOCS_HEADING" "$DOCS_P2" 'gh pr checks --watch'
str_contains AC-014-01-03 "$DOCS_HEADING" "$DOCS_P2" 'neither a pass nor a fail'
# AC-014-01-04 — failing check IDs and log read are named
str_contains AC-014-01-04 "$DOCS_HEADING" "$DOCS_P2" \
  'gh api repos/RexiAI/my-engineering-standards/commits/<head_sha>/check-runs'
str_contains AC-014-01-04 "$DOCS_HEADING" "$DOCS_P2" \
  'gh run list --branch spec/NNN-slug --workflow "Self CI"'
str_contains AC-014-01-04 "$DOCS_HEADING" "$DOCS_P2" 'gh run view <RUN-ID> --log-failed'
# AC-014-01-05 — max 3 rounds, independent of Phase 1, each re-push re-triggers CI
str_contains AC-014-01-05 "$DOCS_HEADING" "$DOCS_P2" 'at most 3'
str_contains AC-014-01-05 "$DOCS_HEADING" "$DOCS_P2" 'independent of Phase 1'
str_contains AC-014-01-05 "$DOCS_HEADING" "$DOCS_P2" 're-triggers CI'
# AC-014-01-06 — exhaustion escalates to the human, never a silent green
str_contains AC-014-01-06 "$DOCS_HEADING" "$DOCS_P2" 'escalates to the human'
str_contains AC-014-01-06 "$DOCS_HEADING" "$DOCS_P2" 'failing check IDs'
str_contains AC-014-01-06 "$DOCS_HEADING" "$DOCS_P2" 'last log evidence'
str_contains AC-014-01-06 "$DOCS_HEADING" "$DOCS_P2" 'silent green'
# AC-014-01-07 — PASS/FAIL per check recorded by the driver
str_contains AC-014-01-07 "$DOCS_HEADING" "$DOCS_P2" 'PASS/FAIL per check'
# AC-014-01-08 — no open-ended re-run phrasing
str_absent  AC-014-01-08 "$DOCS_HEADING" "$DOCS_P2" "$BANNED"
# AC-014-01-09 — ordering dependency on 008 is stated
str_contains AC-014-01-09 "$DOCS_HEADING" "$DOCS_P2" 'spec 008'
str_contains AC-014-01-09 "$DOCS_HEADING" "$DOCS_P2" 'only once'

# ── Task 2 — scripts/run-spec-build.sh post-PR CI check (AC-014-02) ──────────
echo "Task 2 — scripts/run-spec-build.sh post-PR CI check..."
contains AC-014-02-01 "$DRIVER" 'gh pr checks --watch'
contains AC-014-02-02 "$DRIVER" 'run_phase2_loop'
contains AC-014-02-03 "$DRIVER" 'SPEC_FAILING_GATES="ci"'
contains AC-014-02-04 "$DRIVER" 'SPEC_FIX_PHASE=2'
contains AC-014-02-05 "$DRIVER" 'SPEC_FIX_ROUND="$round"'
contains AC-014-02-06 "$DRIVER" 'phase 2 CI budget exhausted'
absent   AC-014-02-07 "$DRIVER" "$BANNED"

# ── Task 3 — fixer: agents/spec-builder.md (AC-014-03) ──────────────────────
BUILDER_FM="$(frontmatter "$BUILDER")"

echo "Task 3 — bounded fix-from-CI-error mode in the builder prompt..."
contains AC-014-03-01 "$BUILDER" 're-invoked'
contains AC-014-03-01 "$BUILDER" 'CI-failure'
contains AC-014-03-01 "$BUILDER" 'failing check'
contains AC-014-03-02 "$BUILDER" 'capped at 3'
contains AC-014-03-02 "$BUILDER" 're-fix endlessly'
contains AC-014-03-03 "$BUILDER" 'complexity'
contains AC-014-03-03 "$BUILDER" 'capped at 3'
str_contains AC-014-03-04 'spec-builder.md frontmatter' "$BUILDER_FM" '"git push*": deny'
contains AC-014-03-04 "$BUILDER" 'scripts/open-spec-pr.sh'
contains AC-014-03-05 "$BUILDER" 'must not read `specs/*/00-informal.md`'
absent AC-014-03-06 "$BUILDER" "$BANNED"

# ── Task 4 — commands/build.md + scripts/run-spec-build.sh (AC-014-04) ───────
echo "Task 4 — bounded phase-2 loop in /build command and driver..."
contains AC-014-04-01 "$BUILD" 'PR URL'
contains AC-014-04-01 "$BUILD" 'Phase 2 post-PR CI loop'
contains AC-014-04-01 "$BUILD" 'spec-builder'
contains AC-014-04-01 "$BUILD" 'scripts/open-spec-pr.sh'
contains AC-014-04-02 "$DRIVER" '--stage repush'
contains AC-014-04-03 "$BUILD" 'independent'
contains AC-014-04-03 "$BUILD" 'max-3'
contains AC-014-04-04 "$BUILD" 'verbatim'
contains AC-014-04-04 "$BUILD" '4th round'
contains AC-014-04-04 "$BUILD" 'escalate to the human'
contains AC-014-04-05 "$BUILD" 'never report a failing run as green'
contains AC-014-04-06 "$DRIVER" 'check_ci_status'
absent AC-014-04-07 "$BUILD" 'gh pr checks'
absent AC-014-04-07 "$BUILD" 'git (commit|push)'
absent AC-014-04-08 "$BUILD" "$BANNED"
while IFS= read -r tok; do
  [ -z "$tok" ] && continue
  if [ -f "$ROOT/agents/$tok.md" ]; then
    pass "AC-014-04-09 — agent '$tok' cited in build.md resolves"
  else
    fail "AC-014-04-09 — agent '$tok' cited but agents/$tok.md does not exist"
  fi
done < <(grep -hoP '`\Kspec-[a-z][a-z0-9-]*' "$BUILD" 2>/dev/null | sort -u || true)
while IFS= read -r script_path; do
  [ -z "$script_path" ] && continue
  if [ -f "$ROOT/$script_path" ]; then
    pass "AC-014-04-09 — script '$script_path' cited in build.md resolves"
  else
    fail "AC-014-04-09 — script '$script_path' cited in build.md does not exist"
  fi
done < <(grep -hoP '`\Kscripts/[a-z0-9-]+\.sh' "$BUILD" 2>/dev/null | sort -u || true)
absent AC-014-04-09 "$BUILD" '\.github/workflows'

# ── Task 5 — scripts/open-spec-pr.sh repush mode (AC-014-05) ─────────────────
echo "Task 5 — fix-round re-push mode in scripts/open-spec-pr.sh..."
contains AC-014-05-01 "$PR_SCRIPT" 'run_stage_repush'
contains AC-014-05-02 "$PR_SCRIPT" 'repush)'
contains AC-014-05-03 "$PR_SCRIPT" 'git push origin "$branch"'
contains AC-014-05-04 "$PR_SCRIPT" '30-report.md'
contains AC-014-05-04 "$PR_SCRIPT" 'master'
contains AC-014-05-04 "$PR_SCRIPT" 'reject_t3_flag'
contains AC-014-05-05 "$PR_SCRIPT" 'check_branch_precondition'
absent AC-014-05-06 "$PR_SCRIPT" "$BANNED"

# ── Summary ──────────────────────────────────────────────────────────────────
echo ""
if [ "$FAILED" -eq 0 ]; then
  echo "Post-PR CI loop check: all assertions hold."
  exit 0
else
  echo "$FAILED assertion(s) failed!"
  exit 1
fi

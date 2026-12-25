#!/bin/bash
# check-specs-archived.sh — Finished specs must be archived before merge.
#
# The spec pipeline archives a spec by moving it to docs/changes/ inside the
# PR (stage 5d, the Archiver, runs scripts/archive-spec.sh — spec 031 moved the
# archive from 5b so it is the genuinely final act, after deploy verification).
# A spec is "finished" once its
# 30-report.md exists (Mutation Runner wrote it). This gate fails when a
# finished spec is still sitting in specs/ with no docs/changes/NNN-slug.md
# archive — i.e. the merge would land pipeline scratch on main. Exception
# (spec 031): a 40-deploy.md recording phase-3 budget exhaustion defers the
# archive to the human and is not a gate failure. The exception requires a
# line-start marker line AND a line-start `Verdict: ESCALATED` (prose that
# merely mentions the marker must not satisfy it).
#
# Uses git ls-files (index-aware) so untracked local scratch under specs/ is
# not policed; only what would actually reach the merge is checked.
#
# Self CI runs this gate at merge readiness — non-draft pull requests and pushes
# to main — not on draft PRs or non-main branch pushes: stage 5b opens the spec
# PR as a draft and stage 5d archives as the final act after deploy verification,
# so the pre-archive state during Phase 2 is expected. The script itself stays
# strict: a finished spec without its archive always exits 1 when run.
#
# Usage:
#   scripts/check-specs-archived.sh [--report]
#
# --report: print a ::warning:: with the resume command per unarchived spec
# and exit 0 (used on draft PRs, spec 056).
#
# Exit codes:
#   0 — every finished spec has an archive (or no finished specs exist)
#   1 — at least one finished spec lacks its docs/changes/NNN-slug.md archive
#
# Standards reference:
#   docs/spec-pipeline/pr-opener.md §Archive in the PR
set -euo pipefail

fail() { echo -e "\033[31m$*\033[0m"; }
pass() { echo -e "\033[32m$*\033[0m"; }

ERRORS=0
REPORT=0
[ "${1:-}" != "--report" ] || REPORT=1

while IFS= read -r report; do
  slug=$(dirname "$report" | sed 's|specs/||')
  archive="docs/changes/$slug.md"
  if git ls-files --error-unmatch "$archive" >/dev/null 2>&1; then
    echo "  [OK] $slug archived -> $archive"
    continue
  fi
  # Spec 031 exception: a spec whose 40-deploy.md records phase-3 budget
  # exhaustion was STOPPED before stage 5d by design — the pipeline halted and
  # escalated to the human, so non-archival is the correct end state, not a
  # violation. Index-aware (git show :path), same source of truth as the
  # archive check itself.
  #
  # Matched at LINE START only (leading whitespace and a markdown bullet are
  # allowed), and only as a pair: a marker line plus a Verdict: ESCALATED line.
  # A spec whose 40-deploy.md merely *mentions* the marker in prose — e.g.
  # explaining that no such marker applies — used to satisfy the exception and
  # silently skip archiving. Line-anchoring makes prose unable to claim it.
  deploy_content="$(git show ":specs/$slug/40-deploy.md" 2>/dev/null || true)"
  marker_re='^[[:space:]]*([-*][[:space:]]+)?(\*\*)?Phase-3 budget exhausted'
  escalated_re='^[[:space:]]*([-*][[:space:]]+)?(\*\*)?Verdict:[[:space:]]*ESCALATED(\*\*)?([[:space:]]|$)'
  if printf '%s\n' "$deploy_content" | grep -qE "$marker_re" &&
    printf '%s\n' "$deploy_content" | grep -qE "$escalated_re"; then
    pass "  [OK] $slug phase-3 budget exhausted (40-deploy.md records escalation) — archival deferred to the human"
    continue
  fi
  if [ "$REPORT" -eq 1 ]; then
    echo "::warning::$slug is finished but not archived — run: scripts/run-spec-build.sh --resume $slug"
    ERRORS=$((ERRORS + 1))
    continue
  fi
  fail "  [FAIL] $slug is finished (has 30-report.md) but not archived — missing $archive"
  echo "         Run: scripts/archive-spec.sh $slug (stage 5d does this automatically)"
  ERRORS=$((ERRORS + 1))
done < <(git ls-files 'specs/*/30-report.md')

if [ "$ERRORS" -ne 0 ] && [ "$REPORT" -eq 1 ]; then
  exit 0
fi
if [ "$ERRORS" -ne 0 ]; then
  fail "$ERRORS finished spec(s) not archived!"
  exit 1
fi

pass "All finished specs archived."
exit 0

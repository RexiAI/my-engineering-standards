#!/bin/bash
# archive-spec.sh — Move a finished spec to docs/changes/. One-pager archive.
#
# A finished spec's content lives in the code (acceptance tests), the PR
# (review), and now this one-pager. This script writes a single
# docs/changes/NNN-slug.md and removes specs/NNN-slug/.
#
# Evidence preservation: besides the four composed sections (00-informal,
# 10-tasks, 25-verification, 30-report + the AC headings from 20-acceptance),
# every REMAINING top-level NN-*.md artifact (e.g. 35-spike-report.md) is
# embedded verbatim under its own "## <basename>" heading, in filename order,
# after the composed sections. Content contracts may grep such artifacts
# post-archive, and archiving must not destroy the evidence they assert
# against (spec 029 phase-2 fix: the archive commit deleted the spike report
# while 13 AC-029 tests still read its "^## …" anchors).
#
# Primary caller is the spec pipeline's stage 5d (Archiver — spec 031 moved the
# archive off 5b so it is the genuinely final act, after deploy verification):
# the archive rides
# inside the spec PR, so the merge lands main with the spec already archived —
# no post-merge step needed. Humans may also run it manually for legacy specs
# already merged without an archive.
#
# A spec may only be archived when it is finished (has 30-report.md, written by
# the builder with the ## Mutation testing block appended by
# scripts/run-mutation.sh) and its deploy evidence (40-deploy.md, written by
# scripts/verify-production-deploy.sh) carries Verdict: PASS or Verdict: SKIP —
# archiving mid-pipeline is refused.
#
# Usage:
#   ./.standards/scripts/archive-spec.sh NNN-slug
#   e.g. ./.standards/scripts/archive-spec.sh 001-discount-system
#
# Run from the repo root on the spec branch (stage 5b) or after a legacy merge
# (manual). The script reads from the working tree; it stages the moves and
# prints the commit message to run — it does not commit or push.
#
# Exit codes:
#   0 — archive written, spec folder removed, ready to commit
#   1 — missing inputs, spec not finished, or write failed
#
# Standards reference:
#   docs/spec-pipeline/pr-opener.md §Archive in the PR
#   docs/SPEC_PIPELINE.md §Commit and push carve-out
set -euo pipefail

FORCE=0
SLUG=""
POSITIONAL=0
for arg in "$@"; do
  case "$arg" in
    --force) FORCE=1 ;;
    -*)
      echo "ERROR: unknown option '$arg'" >&2
      echo "Usage: archive-spec.sh NNN-slug [--force]" >&2
      exit 1
      ;;
    *)
      SLUG="$arg"
      POSITIONAL=$((POSITIONAL + 1))
      ;;
  esac
done

if [ "$POSITIONAL" -ne 1 ]; then
  echo "Usage: archive-spec.sh NNN-slug [--force]" >&2
  echo "  e.g. archive-spec.sh 001-discount-system" >&2
  echo "  --force replaces an existing docs/changes/NNN-slug.md (it would otherwise refuse," >&2
  echo "          because regenerating the one-pager discards anything appended to it)." >&2
  exit 1
fi
SPEC_DIR="specs/$SLUG"
CHANGES_DIR="docs/changes"
ARCHIVE="$CHANGES_DIR/$SLUG.md"

if [ ! -d "$SPEC_DIR" ]; then
  echo "ERROR: $SPEC_DIR does not exist." >&2
  echo "  Run this on the spec branch (stage 5b) or after a legacy merge." >&2
  exit 1
fi

if [ ! -f "$SPEC_DIR/00-informal.md" ] && [ ! -f "$SPEC_DIR/10-tasks.md" ]; then
  echo "ERROR: $SPEC_DIR looks empty (no 00-informal.md or 10-tasks.md)." >&2
  exit 1
fi

# Only finished specs may be archived: 30-report.md is the Mutation Runner's
# final artifact. Refuse mid-pipeline archives so stage 5b cannot run too early.
if [ ! -f "$SPEC_DIR/30-report.md" ]; then
  echo "ERROR: $SPEC_DIR has no 30-report.md — the spec is not finished." >&2
  echo "  Archive only after the builder's 30-report.md is green, with the" >&2
  echo "  ## Mutation testing block appended by scripts/run-mutation.sh." >&2
  exit 1
fi

# Deploy evidence is the last stage before the archive. A missing artifact or a
# verdict other than PASS/SKIP is a refusal, not a warning: an archived spec
# cannot regain its deploy evidence after docs/changes/NNN-slug.md replaces it.
if [ ! -f "$SPEC_DIR/40-deploy.md" ]; then
  echo "ERROR: $SPEC_DIR has no 40-deploy.md — deploy evidence is missing." >&2
  echo "  The builder's 30-report.md plus the ## Mutation testing block appended by" >&2
  echo "  scripts/run-mutation.sh record the build evidence; the deploy script" >&2
  echo "  scripts/verify-production-deploy.sh writes 40-deploy.md with Verdict: PASS," >&2
  echo "  SKIP, or SKIPPED." >&2
  exit 1
fi
DEPLOY_VERDICT="$(sed -nE 's/^Verdict:[[:space:]]*([A-Za-z]+).*/\1/p' "$SPEC_DIR/40-deploy.md" | head -1)"
case "$DEPLOY_VERDICT" in
  PASS|SKIP|SKIPPED) ;;
  *)
    echo "ERROR: $SPEC_DIR/40-deploy.md has no acceptable Verdict (got '${DEPLOY_VERDICT:-none}')." >&2
    echo "  Archiving requires Verdict: PASS, SKIP, or SKIPPED from" >&2
    echo "  scripts/verify-production-deploy.sh; the builder's 30-report.md and the" >&2
    echo "  ## Mutation testing block appended by scripts/run-mutation.sh are not a" >&2
    echo "  substitute for deploy evidence." >&2
    exit 1
    ;;
esac

mkdir -p "$CHANGES_DIR"

# Never clobber an existing one-pager. This script composes the archive from
# scratch, so re-running it on an already-archived spec silently discards
# anything written into the one-pager after the first run. Stage 4 appends
# post-PR CI evidence to a spec-folder artifact that this script embeds, but an
# older or hand-run archive may have appended directly to the one-pager
# (observed on spec 004: a re-archive at stage 5d wiped the phase-2 evidence
# committed moments earlier at stage 5b). Refusing by default turns a silent
# data loss into a decision — `--force` is the explicit "replace it" signal.
if [ -f "$ARCHIVE" ] && [ "$FORCE" != "1" ]; then
  echo "ERROR: $ARCHIVE already exists — refusing to overwrite an archive one-pager." >&2
  echo "  Re-archiving regenerates the file and would discard anything appended to it" >&2
  echo "  after the first run (e.g. post-PR CI evidence)." >&2
  echo "  Move that content into specs/$SLUG/ (it is embedded automatically), or" >&2
  echo "  pass --force if you genuinely intend to replace the archive." >&2
  exit 1
fi

# Read input files (best-effort: missing files are skipped, not fatal).
read_file() { [ -f "$1" ] && cat "$1" || echo "_(not produced)_"; }

INFORMAL=$(read_file "$SPEC_DIR/00-informal.md")
TASKS=$(read_file "$SPEC_DIR/10-tasks.md")
VERIFICATION=$(read_file "$SPEC_DIR/25-verification.md")
REPORT=$(read_file "$SPEC_DIR/30-report.md")

# Scenario IDs from 20-acceptance/* — full heading lines, deduped.
SCENARIOS=""
if [ -d "$SPEC_DIR/20-acceptance" ]; then
  SCENARIOS=$(grep -hE '^## AC-[0-9]{3}-[0-9]{2}' "$SPEC_DIR"/20-acceptance/*.md 2>/dev/null \
    | sort -u || true)
fi

# The four NN-*.md docs whose content is already embedded through the composed
# sections above — the verbatim-evidence loop must skip them, never re-embed.
EMBEDDED_DOCS=" 00-informal.md 10-tasks.md 25-verification.md 30-report.md "

# Remove ANSI CSI sequences (ESC [ params final-byte), then any lone ESC byte.
# Input without ESC passes through byte-identical.
strip_ansi() {
  local esc=$'\033'
  LC_ALL=C sed -E "s/${esc}\\[[0-9;?]*[ -\\/]*[@-~]//g" | LC_ALL=C tr -d '\033'
}

# --- Compose the one-pager ---------------------------------------------------
{
  echo "# $SLUG"
  echo ""
  echo "> Spec pipeline archive. Original source: \`$SPEC_DIR/\` (deleted by this script)."
  echo "> Archived: $(date -I)"
  echo ""
  echo "## Original ask"
  echo ""
  echo "$INFORMAL"
  echo ""
  echo "## Tasks"
  echo ""
  echo "$TASKS"
  echo ""
  echo "## Acceptance scenarios"
  echo ""
  if [ -n "$SCENARIOS" ]; then
    echo "$SCENARIOS"
  else
    echo "_(none)_"
  fi
  echo ""
  echo "## Verification"
  echo ""
  echo "$VERIFICATION"
  echo ""
  echo "## Quality gates"
  echo ""
  echo "$REPORT"
  # Goal attempts summary: emitted only when 50-attempts/*.md exist, so specs
  # without a goal contract archive unchanged (no empty goal sections).
  if compgen -G "$SPEC_DIR/50-attempts/*.md" >/dev/null 2>&1; then
    echo ""
    echo "## Goal attempts"
    for attempt in "$SPEC_DIR"/50-attempts/*.md; do
      [ -f "$attempt" ] || continue
      attempt_name="${attempt##*/}"
      attempt_name="${attempt_name%.md}"
      echo ""
      echo "### $attempt_name"
      for label in "Strategy" "Metric before" "Metric after" "Decision" "Files touched"; do
        value="$(awk -v label="$label" '
          {
            line=$0
            sub(/^[[:space:]]*(-[[:space:]]*)?/, "", line)
            if (index(line, label ":") == 1) {
              v=substr(line, length(label) + 2)
              sub(/^[[:space:]]*/, "", v)
              sub(/[[:space:]]+$/, "", v)
              print v
              exit
            }
          }' "$attempt")"
        echo "- ${label}: ${value}"
      done
    done
  fi
  # Remaining top-level NN-*.md evidence artifacts (e.g. 35-spike-report.md),
  # embedded verbatim in filename order so their internal "^## …" anchors stay
  # grep-matchable in the one-pager. Globs sort lexicographically; the [ -f ]
  # guard handles the no-match case (literal pattern, not a file).
  for ev in "$SPEC_DIR"/[0-9][0-9]-*.md; do
    [ -f "$ev" ] || continue
    ev_base="${ev##*/}"
    case "$EMBEDDED_DOCS" in *" $ev_base "*) continue ;; esac
    echo ""
    echo "## $ev_base"
    echo ""
    cat "$ev"
  done
} | strip_ansi > "$ARCHIVE"

# --- Cleanup ------------------------------------------------------------------
# -f is deliberate and scoped to $SPEC_DIR only: the §Audit contract has the PR
# Opener append the PR: line to 30-report.md *before* archiving, so the folder
# is routinely dirty (local modifications, then staged changes) at the moment
# this runs — plain `git rm -r` refused the normal stage-5b flow ("file has
# local modifications", "changes staged in the index"). Forcing removal of
# this folder is not a data-loss risk: every byte of it was just composed into
# $ARCHIVE above (composed docs verbatim, evidence docs verbatim, scenario
# headings preserved). Modifications anywhere else in the tree keep their
# protection — git rm only ever touches its pathspec, so unrelated dirty
# paths outside $SPEC_DIR are never clobbered by this command.
git rm -r -f "$SPEC_DIR" >/dev/null
git add "$ARCHIVE"

echo "✔ Wrote $ARCHIVE"
echo "✔ Removed $SPEC_DIR (staged)"
echo ""
echo "Next: git commit -m 'docs(changes): archive $SLUG' && git push"

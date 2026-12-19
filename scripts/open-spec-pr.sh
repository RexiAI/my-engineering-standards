#!/usr/bin/env bash
# open-spec-pr.sh — Deterministic T2 owner of the spec-pipeline commit, push,
# draft-PR, and archive carve-out (ADR 0035, spec 049).
#
# Replaces the retired spec-pr-opener LLM agent. Enforces every precondition
# and T3 universal prohibition programmatically before any git write or push:
#   - Current branch must match spec/<NNN-slug> (refuses main, master, others).
#   - specs/<NNN-slug>/30-report.md must exist, have zero FAIL/BLOCK verdicts,
#     and include a green ## Mutation testing block.
#   - when specs/<NNN-slug>/12-goal.md exists, check-goal-contract.sh must
#     pass (contract, attempt records, report evidence, fences, base verifier).
#   - GITHUB_TOKEN and GH_TOKEN must be non-empty for live (non-dry-run) runs;
#     the script never sources env files — stop and report when missing.
#   - T3 prohibitions: rejects --force, -f, --force-with-lease, --merge,
#     --tag, and --delete-branch; contains no force-push, merge, tag, or
#     branch-deletion execution path.
#
# Usage:
#   scripts/open-spec-pr.sh --stage <5b|5d|repush> [--dry-run] <NNN-slug>
#
# Test hooks (optional env overrides for hermetic tests):
#   OPEN_SPEC_PR_AUDIT_CMD         (default: <scripts>/check-audit-trail.sh)
#   OPEN_SPEC_PR_GOAL_CONTRACT_CMD (default: <scripts>/check-goal-contract.sh)
#   OPEN_SPEC_PR_ARCHIVE_CMD       (default: <scripts>/archive-spec.sh)
#   OPEN_SPEC_PR_GH_CMD            (default: gh)
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STAGE=""
DRY_RUN=0
SLUG=""

die() {
  echo "ERROR: $*" >&2
  exit 1
}

reject_t3_flag() {
  die "T3 prohibition violation: flag '$1' is forbidden (no force-push, merge, tag, or branch deletion)."
}

parse_args() {
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --force|-f|--force-with-lease|--merge|--tag|--delete-branch)
        reject_t3_flag "$1" ;;
      --stage)
        [ "$#" -ge 2 ] || die "--stage requires an argument (5b|5d|repush)"
        STAGE="$2"; shift 2 ;;
      --dry-run)
        DRY_RUN=1; shift ;;
      -*)
        die "unknown option '$1'" ;;
      *)
        [ -z "$SLUG" ] || die "unexpected positional argument '$1'"
        SLUG="$1"; shift ;;
    esac
  done
  [ -n "$STAGE" ] || die "missing required --stage <5b|5d|repush>"
  [ -n "$SLUG" ] || die "missing required <NNN-slug>"
  case "$STAGE" in
    5b|5d|repush) ;;
    *) die "invalid --stage '$STAGE' (expected 5b, 5d, or repush)" ;;
  esac
}

check_tokens() {
  [ "$DRY_RUN" -eq 1 ] && return 0
  if [ -z "${GITHUB_TOKEN:-}" ] || [ -z "${GH_TOKEN:-}" ]; then
    die "GITHUB_TOKEN and GH_TOKEN must be non-empty before pushing or opening a PR; stop and load credentials via direnv."
  fi
}

check_branch_precondition() {
  local current expected="spec/$SLUG"
  current="$(git symbolic-ref --short HEAD 2>/dev/null || true)"
  [ -n "$current" ] || die "branch precondition failed: detached HEAD is not allowed"
  if [ "$current" = "main" ] || [ "$current" = "master" ]; then
    die "branch precondition failed: direct commits/pushes to '$current' are forbidden"
  fi
  if [ "$current" != "$expected" ]; then
    die "branch precondition failed: current branch '$current' does not match '$expected'"
  fi
}

check_mutation_block() {
  local report="$1"
  grep -q '^## Mutation testing' "$report" || die "30-report.md precondition failed: missing '## Mutation testing' block"
  local block
  block="$(awk '/^## Mutation testing/{f=1;next} f && /^## /{exit} f{print}' "$report")"
  if printf '%s\n' "$block" | grep -qE '(^|[^A-Za-z])(FAIL|BLOCK)([^A-Za-z]|$)'; then
    die "30-report.md precondition failed: ## Mutation testing block contains FAIL/BLOCK"
  fi
}

check_report_precondition() {
  local report="specs/$SLUG/30-report.md"
  local archive="docs/changes/$SLUG.md"
  if [ "$STAGE" = "repush" ] && [ ! -f "$report" ] && [ -s "$archive" ]; then
    return 0
  fi
  [ -f "$report" ] || die "30-report.md precondition failed: '$report' not found"
  [ -s "$report" ] || die "30-report.md precondition failed: '$report' is empty"
  if grep -qE '(:[[:space:]]*(FAIL|BLOCK)\b|\|[[:space:]]*(FAIL|BLOCK)[[:space:]]*\||^(FAIL|BLOCK)\b)' "$report"; then
    die "30-report.md precondition failed: '$report' contains a FAIL or BLOCK gate verdict"
  fi
  check_mutation_block "$report"
}

run_audit_trail() {
  local audit_cmd="${OPEN_SPEC_PR_AUDIT_CMD:-$SCRIPT_DIR/check-audit-trail.sh}"
  if [ "$DRY_RUN" -eq 1 ]; then
    echo "[dry-run] $audit_cmd $SLUG"
  fi
  "$audit_cmd" "$SLUG" || die "audit-trail gate failed for $SLUG"
}

run_goal_contract() {
  local goal_cmd="${OPEN_SPEC_PR_GOAL_CONTRACT_CMD:-$SCRIPT_DIR/check-goal-contract.sh}"
  [ -f "specs/$SLUG/12-goal.md" ] || return 0
  if [ "$DRY_RUN" -eq 1 ]; then
    echo "[dry-run] $goal_cmd $SLUG"
  fi
  "$goal_cmd" "$SLUG" || die "goal-contract gate failed for $SLUG"
}

extract_task_titles() {
  local tasks_file="specs/$SLUG/10-tasks.md"
  [ -f "$tasks_file" ] || die "missing $tasks_file"
  grep -E '^## Task [0-9]+:' "$tasks_file" || true
}

run_stage_5b() {
  local gh_cmd="${OPEN_SPEC_PR_GH_CMD:-gh}"
  local branch="spec/$SLUG"
  local tasks_md="specs/$SLUG/10-tasks.md"
  local report_md="specs/$SLUG/30-report.md"
  run_audit_trail

  local titles
  titles="$(extract_task_titles)"
  local body="Implements spec \`$SLUG\`.\n\n- Tasks: \`$tasks_md\`\n- Report: \`$report_md\`"

  if [ "$DRY_RUN" -eq 1 ]; then
    echo "[dry-run] Planned per-task conventional commits (excluding runs.jsonl):"
    while IFS= read -r t; do
      [ -n "$t" ] && echo "  git commit -m \"feat($SLUG): $t\""
    done <<< "$titles"
    echo "[dry-run] git push -u origin $branch"
    echo "[dry-run] $gh_cmd pr create --draft --head $branch --title \"feat($SLUG): implement $SLUG\" --body \"$body\""
    return 0
  fi

  # Stage all changes except runs.jsonl (which belongs only in the stage-5d archive commit)
  git add -A -- ':!runs.jsonl'
  if ! git diff --cached --quiet; then
    local first_title
    first_title="$(printf '%s\n' "$titles" | head -1)"
    git commit -m "feat($SLUG): ${first_title:-implement $SLUG}"
  fi
  git push -u origin "$branch"
  "$gh_cmd" pr create --draft --head "$branch" \
    --title "feat($SLUG): implement $SLUG" \
    --body "$(printf '%b' "$body")"
}

run_stage_5d() {
  local archive_cmd="${OPEN_SPEC_PR_ARCHIVE_CMD:-$SCRIPT_DIR/archive-spec.sh}"
  local branch="spec/$SLUG"

  if [ "$DRY_RUN" -eq 1 ]; then
    echo "[dry-run] $archive_cmd $SLUG"
    echo "[dry-run] git add docs/changes/$SLUG.md specs/$SLUG runs.jsonl"
    echo "[dry-run] git commit -m \"docs($SLUG): archive spec and record run ledger\""
    echo "[dry-run] git push origin $branch"
    return 0
  fi

  "$archive_cmd" "$SLUG"
  git add "docs/changes/$SLUG.md"
  git add -u "specs/$SLUG" 2>/dev/null || true
  [ -f runs.jsonl ] && git add runs.jsonl
  if ! git diff --cached --quiet; then
    git commit -m "docs($SLUG): archive spec and record run ledger"
  fi
  git push -u origin "$branch"
}

run_stage_repush() {
  local branch="spec/$SLUG"
  if [ "$DRY_RUN" -eq 1 ]; then
    echo "[dry-run] git push origin $branch"
    return 0
  fi
  git add -A -- ':!runs.jsonl'
  if ! git diff --cached --quiet; then
    git commit -m "fix($SLUG): address phase 2 CI failure"
  fi
  git push origin "$branch"
}

main() {
  parse_args "$@"
  check_tokens
  check_branch_precondition
  check_report_precondition
  run_goal_contract
  case "$STAGE" in
    5b)     run_stage_5b ;;
    5d)     run_stage_5d ;;
    repush) run_stage_repush ;;
  esac
}

main "$@"

#!/usr/bin/env bash
# check-goal-contract.sh — Deterministic gate for measurable-goal specs
# (ADR 0036, spec 051).
#
# Usage:
#   scripts/check-goal-contract.sh [--base <ref>] <slug> [SPECS_DIR]
#
# Validates specs/<slug>/12-goal.md when present:
#   - the six required sections exist and are non-empty
#   - Verification has a non-empty `Verifier path:` line, `GOAL MET` and
#     `NOT YET`, and the verifier path is listed in Fences
#   - Fences has a non-empty fenced path block
#   - Budget has an attempt cap and a stall rule
#   - each 50-attempts/*.md carries the required labels and a valid Decision
#   - 30-report.md, when present, carries a non-empty `## Goal` section
#   - no changed tracked/untracked path matches a fenced path (base ref default
#     SPEC_BASE_REF or main; an unresolvable base ref exits 2, fail closed)
#
# A spec without 12-goal.md exits 0: no goal contract is never a gate failure.
set -euo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
NC='\033[0m'

SLUG=""
SPECS_DIR="specs"
BASE_REF="${SPEC_BASE_REF:-main}"
VIOLATIONS=0

fail() { echo -e "${RED}FAIL${NC} $*"; VIOLATIONS=$((VIOLATIONS + 1)); }
pass() { echo -e "${GREEN}PASS${NC} $*"; }

parse_args() {
  local positional=()
  while [ $# -gt 0 ]; do
    case "$1" in
      --base)
        [ $# -ge 2 ] || { echo "check-goal-contract: --base requires a ref" >&2; exit 2; }
        BASE_REF="$2"; shift 2 ;;
      --base=*)
        BASE_REF="${1#--base=}"; shift ;;
      -*)
        echo "check-goal-contract: unknown option '$1'" >&2; exit 2 ;;
      *)
        positional+=("$1"); shift ;;
    esac
  done
  [ "${#positional[@]}" -ge 1 ] || {
    echo "usage: check-goal-contract.sh [--base <ref>] <slug> [SPECS_DIR]" >&2
    exit 2
  }
  SLUG="${positional[0]}"
  [ "${#positional[@]}" -lt 2 ] || SPECS_DIR="${positional[1]}"
}

# section_body <file> <heading> — body of `## <heading>` until the next
# top-level heading, ignoring headings inside fenced code blocks.
section_body() {
  awk -v heading="## $2" '
    function toggles_fence(line) { return line ~ /^[[:space:]]*(```|~~~)/ }
    toggles_fence($0) { infence = !infence }
    !infence && $0 == heading { active = 1; next }
    !infence && active && /^## / { exit }
    active { print }
  ' "$1"
}

# has_content <text> — true when the text has a non-whitespace character.
has_content() {
  [ -n "$(printf '%s' "$1" | tr -d '[:space:]')" ]
}

# fenced_entries <file> — path/glob lines inside the Fences fenced block.
fenced_entries() {
  section_body "$1" "Fences" | awk '
    /^[[:space:]]*(```|~~~)/ { infence = !infence; next }
    infence { print }
  ' | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' | grep -v '^$' || true
}

# fence_matches <path> <fence-entry> — exact, directory-prefix, or glob match.
fence_matches() {
  local path="$1" fence="$2"
  fence="${fence#./}"
  case "$fence" in
    */) [[ "$path" == "$fence"* ]] ;;
    *) [[ "$path" == $fence ]] ;;
  esac
}

check_sections() {
  local goal="$1" heading body
  local required=("Goal" "Verification" "Guard metrics" "Fences" "Budget" "Delivery")
  for heading in "${required[@]}"; do
    body="$(section_body "$goal" "$heading")"
    if ! has_content "$body"; then
      fail "missing or empty required section: ## $heading"
    fi
  done
}

check_verification() {
  local goal="$1" body verifier_path
  body="$(section_body "$goal" "Verification")"
  verifier_path="$(printf '%s\n' "$body" | sed -nE 's/^[[:space:]]*Verifier path:[[:space:]]*(.*)$/\1/p' | head -1 | sed -e 's/[[:space:]]*$//')"
  if [ -z "$verifier_path" ]; then
    fail "Verification lacks a non-empty Verifier path: line"
  fi
  printf '%s\n' "$body" | grep -qF 'GOAL MET' || fail "Verification lacks the GOAL MET token"
  printf '%s\n' "$body" | grep -qF 'NOT YET' || fail "Verification lacks the NOT YET token"
  VERIFIER_PATH="$verifier_path"
}

check_fences() {
  local goal="$1" entries entry listed=0
  entries="$(fenced_entries "$goal")"
  if ! has_content "$entries"; then
    fail "Fences fenced block is empty"
    return 0
  fi
  if [ -n "${VERIFIER_PATH:-}" ]; then
    while IFS= read -r entry; do
      [ -n "$entry" ] || continue
      if fence_matches "$VERIFIER_PATH" "$entry"; then
        listed=1
        break
      fi
    done <<< "$entries"
    [ "$listed" -eq 1 ] || fail "Verifier path '$VERIFIER_PATH' is not listed in Fences"
  fi
}

check_budget() {
  local goal="$1" body
  body="$(section_body "$goal" "Budget")"
  printf '%s\n' "$body" | grep -Eiq 'attempts?[^0-9]*[0-9]+|[0-9]+[[:space:]]+attempts?' \
    || fail "Budget lacks an attempt cap"
  printf '%s\n' "$body" | grep -Eiq 'stall|consecutive[^.]*non-improving' \
    || fail "Budget lacks a stall rule"
}

check_attempt_records() {
  local dir="$1" file label
  [ -d "$dir" ] || return 0
  for file in "$dir"/*.md; do
    [ -f "$file" ] || continue
    for label in "Strategy" "Metric before" "Metric after" "Files touched"; do
      if ! grep -qE "^[[:space:]]*(-[[:space:]]*)?${label}:[[:space:]]*[^[:space:]]" "$file"; then
        fail "attempt record $file lacks a non-empty $label: label"
      fi
    done
    local decision
    decision="$(sed -nE 's/^[[:space:]]*(-[[:space:]]*)?Decision:[[:space:]]*(.*)$/\2/p' "$file" | head -1 | sed -e 's/[[:space:]]*$//')"
    case "$decision" in
      kept|discarded) ;;
      *) fail "attempt record $file has invalid Decision: '${decision:-missing}' (must be kept or discarded)" ;;
    esac
  done
}

check_report() {
  local report="$1"
  [ -f "$report" ] || return 0
  if ! has_content "$(section_body "$report" "Goal")"; then
    fail "30-report.md exists without a non-empty ## Goal section"
  fi
}

# check_fences_diff <goal> — changed tracked/untracked paths vs base ref.
check_fences_diff() {
  local goal="$1" git_root entries changed file entry
  git_root="$(git rev-parse --show-toplevel 2>/dev/null || true)"
  if [ -z "$git_root" ] || ! git -C "$git_root" rev-parse --verify --quiet "${BASE_REF}^{commit}" >/dev/null 2>&1; then
    echo "ERROR: cannot resolve base ref '$BASE_REF' — failing closed" >&2
    exit 2
  fi
  entries="$(fenced_entries "$goal")"
  [ -n "$entries" ] || return 0
  changed="$( { git -C "$git_root" diff --name-only "$BASE_REF" -- 2>/dev/null || true; \
               git -C "$git_root" ls-files --others --exclude-standard 2>/dev/null || true; } | sort -u )"
  while IFS= read -r file; do
    [ -n "$file" ] || continue
    while IFS= read -r entry; do
      [ -n "$entry" ] || continue
      if fence_matches "$file" "$entry"; then
        fail "fenced path changed: $file (matches fence '$entry')"
      fi
    done <<< "$entries"
  done <<< "$changed"
}

main() {
  parse_args "$@"
  local spec_dir="$SPECS_DIR/$SLUG"
  local goal="$spec_dir/12-goal.md"
  if [ ! -f "$goal" ]; then
    echo "No goal contract to check for $SLUG ($goal not found)."
    exit 0
  fi

  VERIFIER_PATH=""
  check_sections "$goal"
  check_verification "$goal"
  check_fences "$goal"
  check_budget "$goal"
  check_attempt_records "$spec_dir/50-attempts"
  check_report "$spec_dir/30-report.md"

  if [ "$VIOLATIONS" -gt 0 ]; then
    echo -e "${RED}✘ Goal-contract check: $VIOLATIONS violation(s).${NC}"
    exit 1
  fi

  check_fences_diff "$goal"
  if [ "$VIOLATIONS" -gt 0 ]; then
    echo -e "${RED}✘ Goal-contract check: $VIOLATIONS violation(s).${NC}"
    exit 1
  fi

  pass "goal contract valid for $SLUG"
  exit 0
}

main "$@"

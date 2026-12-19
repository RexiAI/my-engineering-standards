#!/usr/bin/env bash
# check-goal-contract.sh — Deterministic gate for measurable-goal specs
# (ADR 0036, spec 051).
#
# Usage:
#   scripts/check-goal-contract.sh [--base <ref>] <slug> [SPECS_DIR]
#
# Validates specs/<slug>/12-goal.md when present:
#   - the six required sections exist and are non-empty
#   - Verification has a non-empty repo-relative `Verifier path:` line,
#     `GOAL MET` and `NOT YET`, and the verifier path is listed in Fences
#   - Fences has a non-empty fenced path block
#   - Budget has an attempt cap and a stall rule
#   - each 50-attempts/NN-<slug>.md carries the required labels and valid
#     Decision outside its Diff fenced block, plus a Diff fenced block
#   - 30-report.md is required and carries a non-empty `## Goal` section with
#     baseline, final metric, attempt counts, kept/discarded counts, and the
#     final verifier output/token
#   - no changed tracked/untracked/ignored path matches a fenced path (base
#     ref default SPEC_BASE_REF or main; an unresolvable base ref exits 2,
#     fail closed)
#   - the verifier path exists on the base branch before the spec branch;
#     a new/untracked verifier fails with an explicit message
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
  local compact
  compact="${1//[[:space:]]/}"
  [ -n "$compact" ]
}

# fenced_entries <file> — path/glob lines inside the Fences fenced block.
fenced_entries() {
  section_body "$1" "Fences" | awk '
    function trim(s) { sub(/^[[:space:]]+/, "", s); sub(/[[:space:]]+$/, "", s); return s }
    /^[[:space:]]*(```|~~~)/ { infence = !infence; next }
    infence { line = trim($0); if (line != "") print line }
  '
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

# safe_relative_path <path> — repo-relative, no absolute path or ".." segment.
safe_relative_path() {
  local path="$1"
  [ -n "$path" ] || return 1
  case "$path" in
    /*) return 1 ;;
  esac
  if [[ "$path" =~ (^|/)\.\.(/|$) ]]; then
    return 1
  fi
  return 0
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
  verifier_path="$(awk '
    /^[[:space:]]*Verifier path:/ {
      line=$0
      sub(/^[[:space:]]*Verifier path:[[:space:]]*/, "", line)
      sub(/[[:space:]]+$/, "", line)
      print line
      exit
    }' <<< "$body")"
  if [ -z "$verifier_path" ]; then
    fail "Verification lacks a non-empty Verifier path: line"
  elif ! safe_relative_path "$verifier_path"; then
    fail "Verifier path '$verifier_path' must be repo-relative without '..' or an absolute path"
    verifier_path=""
  fi
  grep -qF 'GOAL MET' <<< "$body" || fail "Verification lacks the GOAL MET token"
  grep -qF 'NOT YET' <<< "$body" || fail "Verification lacks the NOT YET token"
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
  if ! grep -Eiq 'attempts?[^0-9]*[1-9][0-9]*|[1-9][0-9]*[[:space:]]+attempts?' <<< "$body"; then
    fail "Budget lacks an attempt cap"
  fi
  if ! grep -Eiq 'stall[^[:cntrl:]]*[1-9][0-9]*|[1-9][0-9]*[[:space:]]+consecutive[^.]*non-improving' <<< "$body"; then
    fail "Budget lacks a stall rule"
  fi
}

# attempt_header <file> — lines before the `Diff:` label; label checks read
# only this region so diff context lines cannot satisfy Strategy/Decision/etc.
attempt_header() {
  awk '
    /^[[:space:]]*(-[[:space:]]*)?Diff:[[:space:]]*$/ { exit }
    { print }
  ' "$1"
}

# attempt_diff_valid <file> — `Diff:` is followed by a fenced block (empty ok).
attempt_diff_valid() {
  awk '
    BEGIN { state = 0 }
    state == 0 && /^[[:space:]]*(-[[:space:]]*)?Diff:[[:space:]]*$/ { state = 1; next }
    state == 1 {
      if ($0 ~ /^[[:space:]]*$/) next
      if ($0 ~ /^[[:space:]]*(```|~~~)/) { state = 2; next }
      exit 1
    }
    state == 2 {
      if ($0 ~ /^[[:space:]]*(```|~~~)[[:space:]]*$/) { state = 3; exit 0 }
    }
    END { if (state != 3) exit 1 }
  ' "$1"
}

check_attempt_records() {
  local dir="$1" file base header label decision
  [ -d "$dir" ] || return 0
  for file in "$dir"/*.md; do
    [ -f "$file" ] || continue
    base="${file##*/}"
    if ! [[ "$base" =~ ^[0-9]{2}-[a-z0-9-]+\.md$ ]]; then
      fail "attempt record $file has invalid filename (expected NN-<slug>.md: two digits, lowercase kebab)"
    fi
    if ! grep -qE '^[[:space:]]*(-[[:space:]]*)?Diff:[[:space:]]*$' "$file"; then
      fail "attempt record $file lacks a Diff: line"
    elif ! attempt_diff_valid "$file"; then
      fail "attempt record $file Diff: is not followed by a fenced block"
    fi
    header="$(attempt_header "$file")"
    for label in "Strategy" "Metric before" "Metric after" "Files touched"; do
      if ! grep -qE "^[[:space:]]*(-[[:space:]]*)?${label}:[[:space:]]*[^[:space:]]" <<< "$header"; then
        fail "attempt record $file lacks a non-empty $label: label"
      fi
    done
    decision="$(awk '
      /^[[:space:]]*(-[[:space:]]*)?Decision:/ {
        line=$0
        sub(/^[[:space:]]*(-[[:space:]]*)?Decision:[[:space:]]*/, "", line)
        sub(/[[:space:]]+$/, "", line)
        print line
        exit
      }' <<< "$header")"
    case "$decision" in
      kept|discarded) ;;
      *) fail "attempt record $file has invalid Decision: '${decision:-missing}' (must be kept or discarded)" ;;
    esac
  done
}

check_report() {
  local report="$1" body
  if [ ! -f "$report" ]; then
    fail "12-goal.md requires 30-report.md with a ## Goal section (30-report.md not found)"
    return 0
  fi
  body="$(section_body "$report" "Goal")"
  if ! has_content "$body"; then
    fail "30-report.md exists without a non-empty ## Goal section"
    return 0
  fi
  if ! grep -Eiq 'baseline[^[:cntrl:]]*[0-9]|baseline:[[:space:]]*[^[:space:]]|metric before:[[:space:]]*[^[:space:]]' <<< "$body"; then
    fail "30-report.md ## Goal lacks baseline evidence"
  fi
  if ! grep -Eiq 'final metric[^[:cntrl:]]*[0-9]|final metric:[[:space:]]*[^[:space:]]|metric after:[[:space:]]*[^[:space:]]' <<< "$body"; then
    fail "30-report.md ## Goal lacks final metric evidence"
  fi
  if ! grep -Eiq 'attempts?[^0-9]*[0-9]+|[0-9]+[[:space:]]+attempts?' <<< "$body"; then
    fail "30-report.md ## Goal lacks attempt count evidence"
  fi
  if ! grep -Eiq 'kept[^0-9]*[0-9]+|[0-9]+[[:space:]]+kept' <<< "$body"; then
    fail "30-report.md ## Goal lacks kept-attempt count evidence"
  fi
  if ! grep -Eiq 'discarded[^0-9]*[0-9]+|[0-9]+[[:space:]]+discarded' <<< "$body"; then
    fail "30-report.md ## Goal lacks discarded-attempt count evidence"
  fi
  if ! grep -Eq 'GOAL MET|NOT YET' <<< "$body" && \
     ! grep -Eiq 'final verifier output[^:]*:[[:space:]]*[^[:space:]]' <<< "$body"; then
    fail "30-report.md ## Goal lacks the final verifier output/token"
  fi
}

# check_fences_diff <goal> — changed tracked/untracked/ignored paths vs base ref.
check_fences_diff() {
  local goal="$1" git_root entries changed tracked untracked ignored file entry
  local verifier_missing=0
  git_root="$(git rev-parse --show-toplevel 2>/dev/null || true)"
  if [ -z "$git_root" ] || ! git -C "$git_root" rev-parse --verify --quiet "${BASE_REF}^{commit}" >/dev/null 2>&1; then
    echo "ERROR: cannot resolve base ref '$BASE_REF' — failing closed" >&2
    exit 2
  fi
  entries="$(fenced_entries "$goal")"
  [ -n "$entries" ] || return 0
  if [ -n "${VERIFIER_PATH:-}" ]; then
    if ! git -C "$git_root" cat-file -e "${BASE_REF}:${VERIFIER_PATH}" 2>/dev/null; then
      fail "Verifier path '$VERIFIER_PATH' does not exist on base '$BASE_REF' — commit the verifier on the base branch before starting the spec branch"
      verifier_missing=1
    fi
  fi
  if ! tracked="$(git -C "$git_root" diff --no-renames --name-only "$BASE_REF" --)"; then
    echo "ERROR: git diff against '$BASE_REF' failed — failing closed" >&2
    exit 2
  fi
  if ! untracked="$(git -C "$git_root" ls-files --others --exclude-standard)"; then
    echo "ERROR: git ls-files failed — failing closed" >&2
    exit 2
  fi
  if ! ignored="$(git -C "$git_root" ls-files --others --ignored --exclude-standard)"; then
    echo "ERROR: git ls-files --ignored failed — failing closed" >&2
    exit 2
  fi
  changed="$(printf '%s\n%s\n%s\n' "$tracked" "$untracked" "$ignored" | sort -u | awk 'NF')"
  while IFS= read -r file; do
    [ -n "$file" ] || continue
    while IFS= read -r entry; do
      [ -n "$entry" ] || continue
      if fence_matches "$file" "$entry"; then
        if [ "$verifier_missing" -eq 1 ] && [ "$file" = "$VERIFIER_PATH" ]; then
          continue
        fi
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

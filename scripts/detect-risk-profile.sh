#!/bin/bash
# detect-risk-profile.sh — Decide whether a spec or a diff is high risk.
#
# Risk never adds an agent. A `risk=high` result means the resolver adds four
# deterministic gates and `human_review=required`; the implementing-agent count
# stays whatever the capability class already decided.
#
# Usage:
#   scripts/detect-risk-profile.sh <spec-dir>
#   scripts/detect-risk-profile.sh --diff <base>
#
# `<spec-dir>` mode reads `<spec-dir>/10-tasks.md`: an exact `Risk: high` line
# sets high, otherwise a named file path that matches config/risk-paths.txt sets
# high. `--diff <base>` reads `git diff --name-only <base>...HEAD` and never
# reads `10-tasks.md`.
#
# Output (stdout):
#   risk=standard|high
#   reason=<declared:10-tasks.md | path:<path> | diff:<path> | no-risk-path>
#
# Exit codes:
#   0 — a risk value was produced
#   2 — usage error, missing input, or a base ref that does not resolve
#
# A missing input is never treated as low risk: it exits 2 and prints nothing.
#
# Standards reference:
#   docs/spec-pipeline/harness-modes.md
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RISK_PATHS="$SCRIPT_DIR/../config/risk-paths.txt"

die() { echo "detect-risk-profile: $1" >&2; exit 2; }

usage() {
  echo "usage: scripts/detect-risk-profile.sh <spec-dir> | --diff <base>" >&2
}

# path_matches <path> — 0 when <path> matches any committed risk pattern.
path_matches() {
  local path="$1" pattern
  while IFS= read -r pattern; do
    [ -n "$pattern" ] || continue
    case "$pattern" in \#*) continue ;; esac
    # shellcheck disable=SC2254  # the pattern is intentional
    case "$path" in $pattern) return 0 ;; esac
  done < "$RISK_PATHS"
  return 1
}

# named_paths <tasks-file> — every backticked token that looks like a file path.
named_paths() {
  local token
  grep -oE '`[^`]+`' "$1" 2>/dev/null | tr -d '`' | while IFS= read -r token; do
    token="${token#./}"
    case "$token" in
      ''|*[[:space:]]*) continue ;;
      */*|*.*) printf '%s\n' "$token" ;;
    esac
  done | sort -u
}

emit_high() {
  printf 'risk=high\n'
  printf 'reason=%s\n' "$1"
}

emit_standard() {
  printf 'risk=standard\n'
  printf 'reason=%s\n' "$1"
}

# spec_mode <spec-dir> — declared line, then named paths.
spec_mode() {
  local spec="$1" tasks="$1/10-tasks.md" path
  [ -d "$spec" ] || die "spec folder not found: $spec"
  [ -f "$tasks" ] || die "missing required input: $tasks"
  if grep -qx 'Risk: high' "$tasks"; then
    emit_high "declared:10-tasks.md"
    return 0
  fi
  while IFS= read -r path; do
    [ -n "$path" ] || continue
    if path_matches "$path"; then
      emit_high "path:$path"
      return 0
    fi
  done <<< "$(named_paths "$tasks")"
  emit_standard "no-risk-path"
}

# diff_mode <base> — the real changed-file list; never reads 10-tasks.md.
diff_mode() {
  local base="$1" changed path
  git rev-parse --verify --quiet "$base^{commit}" >/dev/null 2>&1 \
    || die "base ref does not resolve: $base"
  if ! changed="$(git diff --name-only "$base"...HEAD 2>/dev/null)"; then
    die "git diff failed for base: $base"
  fi
  while IFS= read -r path; do
    [ -n "$path" ] || continue
    if path_matches "$path"; then
      emit_high "diff:$path"
      return 0
    fi
  done <<< "$changed"
  emit_standard "no-risk-path"
}

[ -f "$RISK_PATHS" ] || die "missing required input: $RISK_PATHS"

case "${1:-}" in
  --diff)
    [ $# -eq 2 ] || { usage; exit 2; }
    diff_mode "$2"
    ;;
  -h|--help)
    usage
    exit 0
    ;;
  '')
    usage
    exit 2
    ;;
  -*)
    die "unknown option: $1"
    ;;
  *)
    [ $# -eq 1 ] || { usage; exit 2; }
    spec_mode "$1"
    ;;
esac

#!/usr/bin/env bash
# principles-budget.sh — show SRP god-file headroom before and during a build
# (ADR 0037). The complexity-and-principles gate judges file size only at the
# end of Stage 2; this script makes the same thresholds visible up front so the
# builder never discovers at the final gate that it grew a file already over
# 150 lines / 15 methods.
#
# Usage:
#   scripts/principles-budget.sh [--changed] [--strict] [<base-ref>]
#
#   <base-ref>  ref to compare against (default: merge-base of HEAD with the
#               origin default branch, see spec-gate-defaults.sh base-ref).
#   --changed   list only files changed since <base-ref> (default: every
#               tracked non-test source file that is OVER or NEAR a threshold,
#               plus every changed file).
#   --strict    exit 1 when a changed file crosses a threshold or grows a
#               file that was already over it (what the ratcheted gate FAILs).
#
# Output: one row per file — STATUS (OVER|NEAR|OK), lines/threshold,
# methods/threshold, line headroom, and the growth since <base-ref>.
# Exit: 0 report only; 1 --strict violation; 2 usage / not a git repo.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/gate-analysis-lib.sh
. "$SCRIPT_DIR/gate-analysis-lib.sh"

METHOD_THR=15
CHANGED_ONLY=0
STRICT=0
BASE_REF=""

abs_of() {
  case "$1" in
    /*) printf '%s' "$1" ;;
    *) printf '%s' "$(pwd)/$1" ;;
  esac
}

lang_for() { # lang_for <path> — analyzer language, "" when not audited
  case "$1" in
    *.py) echo python ;;
    *.java) echo java ;;
    *.go) echo go ;;
    *.ts|*.tsx|*.js|*.jsx|*.mjs|*.cjs) echo node ;;
    *.rs) echo rust ;;
    *.css|*.scss) echo css ;;
    *) echo "" ;;
  esac
}

is_test_path() {
  printf '%s' "$1" | grep -qE '(^|/)(tests?|__tests__|node_modules|vendor|dist|build)/|(^|/)test_[^/]*\.py$|_test\.(py|go)$|\.(test|spec)\.[jt]sx?$|(^|/)conftest\.py$|Test\.java$'
}

line_thr() { if [ "$1" = css ]; then echo 200; else echo 150; fi; }

parse_args() {
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --changed) CHANGED_ONLY=1 ;;
      --strict) STRICT=1 ;;
      -h|--help) sed -n '2,22p' "$0"; exit 0 ;;
      -*) echo "ERROR: unknown option '$1'" >&2; exit 2 ;;
      *) BASE_REF="$1" ;;
    esac
    shift
  done
}

changed_files() {
  { git diff --name-only "$BASE_REF" -- 2>/dev/null; git ls-files --others --exclude-standard; } | sort -u
}

candidate_files() {
  if [ "$CHANGED_ONLY" -eq 1 ]; then changed_files; return; fi
  { git ls-files; git ls-files --others --exclude-standard; } | sort -u
}

status_of() { # status_of <lines> <methods> <line_thr>
  if [ "$1" -gt "$3" ] || [ "$2" -gt "$METHOD_THR" ]; then echo OVER
  elif [ "$(($1 * 10))" -ge "$(($3 * 8))" ] || [ "$(($2 * 10))" -ge "$((METHOD_THR * 8))" ]; then echo NEAR
  else echo OK
  fi
}

# violates <lines> <methods> <thr> <base "l m" or "new"> — 0 when the ratcheted
# gate would FAIL this OVER, changed file.
violates() {
  [ "$4" = new ] && return 0
  local bl="${4% *}" bm="${4#* }"
  if [ "$bl" -le "$3" ] && [ "$bm" -le "$METHOD_THR" ]; then return 0; fi
  [ "$1" -gt "$bl" ] || [ "$2" -gt "$bm" ]
}

# row <file> <changed 0|1> — print one row; sets ROW_VIOLATION=1 on a ratchet violation.
row() {
  local f="$1" changed="$2" lang thr lines methods status base note=""
  lang=$(lang_for "$f"); thr=$(line_thr "$lang")
  lines=$(wc -l < "$f" | tr -d ' ')
  methods=$(srp_method_count "$f" "$lang")
  status=$(status_of "$lines" "$methods" "$thr")
  [ "$changed" = 1 ] || [ "$status" != OK ] || return 0
  base=$(srp_base_metrics "$f" "$lang") || base=new
  if [ "$changed" = 1 ]; then
    note="changed: new file"
    [ "$base" = new ] || note="changed: +$((lines - ${base% *})) lines, +$((methods - ${base#* })) methods"
  fi
  printf '%-4s %-60s %5s/%-3s %3s/%-3s headroom=%-5s %s\n' "$status" "$f" "$lines" "$thr" \
    "$methods" "$METHOD_THR" "$((thr - lines))" "$note"
  if [ "$changed" = 1 ] && [ "$status" = OVER ] && violates "$lines" "$methods" "$thr" "$base"; then
    ROW_VIOLATION=1
  fi
}

main() {
  parse_args "$@"
  git rev-parse --show-toplevel >/dev/null 2>&1 || { echo "ERROR: not inside a git repository" >&2; exit 2; }
  cd "$(git rev-parse --show-toplevel)"
  [ -n "$BASE_REF" ] || BASE_REF="$("$SCRIPT_DIR/spec-gate-defaults.sh" base-ref 2>/dev/null || true)"
  [ -n "$BASE_REF" ] || BASE_REF=HEAD
  git rev-parse --verify --quiet "$BASE_REF^{commit}" >/dev/null || { echo "ERROR: unknown base ref '$BASE_REF'" >&2; exit 2; }

  local changed f violations=0 is_changed
  changed=$(changed_files)
  echo "principles-budget: base=$BASE_REF thresholds: 150 lines (css 200) / $METHOD_THR methods per file"
  echo "Rule: never grow an OVER file — split it or put new code in a new module."
  while IFS= read -r f; do
    [ -n "$f" ] && [ -f "$f" ] || continue
    [ -n "$(lang_for "$f")" ] || continue
    is_test_path "$f" && continue
    ROW_VIOLATION=0
    is_changed=0
    printf '%s\n' "$changed" | grep -qxF "$f" && is_changed=1
    row "$f" "$is_changed"
    violations=$((violations + ROW_VIOLATION))
  done < <(candidate_files)
  if [ "$violations" -gt 0 ]; then
    echo "principles-budget: $violations changed file(s) over threshold and grown — the complexity-and-principles gate will FAIL"
    [ "$STRICT" -eq 0 ] || exit 1
  fi
  exit 0
}

main "$@"

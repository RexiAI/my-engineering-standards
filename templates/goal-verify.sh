#!/usr/bin/env bash
set -euo pipefail

# Goal verifier template — copy into the consuming repo and configure the
# commands below. The verifier script itself must be committed to the base
# branch (default `main`) before the spec branch starts: the fence check
# compares against the base ref and rejects a new/untracked verifier.
#
# Main sequence, in this fixed order:
#   1. fences      — fail before guards/metric if a fenced path changed
#   2. guards      — fail before the primary metric if a guard metric fails
#   3. primary     — measure the metric; print GOAL MET or NOT YET
#
# Every setting is overridable from the environment for local/test runs.

BASE_REF="${GOAL_FENCE_BASE_REF:-${BASE_REF:-main}}"
FENCED_PATHS="${FENCED_PATHS:-scripts/goal-verify.sh}"
GUARD_COMMANDS="${GUARD_COMMANDS:-${GUARD_CMD:-true}}"
METRIC_CMD="${METRIC_CMD:-echo UNCONFIGURED_METRIC}"
THRESHOLD="${THRESHOLD:-200}"
LOWER_IS_BETTER="${LOWER_IS_BETTER:-1}"

# fence_matches <path> <fence-entry> — exact, directory-prefix, or glob match.
fence_matches() {
  local path="$1" fence="$2"
  fence="${fence#./}"
  case "$fence" in
    */) [[ "$path" == "$fence"* ]] ;;
    *) [[ "$path" == $fence ]] ;;
  esac
}

# resolve_self_path <git-root> — verifier path relative to the repo root, or
# empty when the verifier runs from outside the repository (e.g., a test
# invoking the template file directly from another repo).
resolve_self_path() {
  local root="$1" root_real script_dir script_abs
  root_real="$(cd "$root" && pwd -P)" || return 0
  script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)" || return 0
  script_abs="$script_dir/$(basename "${BASH_SOURCE[0]}")"
  case "$script_abs" in
    "$root_real"/*) printf '%s' "${script_abs#"$root_real"/}" ;;
  esac
}

# check_fences — any changed (tracked vs base ref, untracked, or ignored
# untracked) file matching a fenced path/glob prints FAIL: and exits non-zero.
check_fences() {
  local root tracked untracked ignored changed file fence self_path self_fenced=0
  if ! git rev-parse --verify --quiet "${BASE_REF}^{commit}" >/dev/null 2>&1; then
    echo "FAIL: cannot resolve fence base ref '${BASE_REF}'"
    exit 1
  fi
  if ! root="$(git rev-parse --show-toplevel 2>/dev/null)"; then
    echo "FAIL: cannot resolve git repository root"
    exit 1
  fi
  self_path="$(resolve_self_path "$root")"
  if [ -n "$self_path" ]; then
    while IFS= read -r fence; do
      [ -n "$fence" ] || continue
      fence="${fence#./}"
      if fence_matches "$self_path" "$fence"; then
        self_fenced=1
        break
      fi
    done <<< "$FENCED_PATHS"
    if [ "$self_fenced" -eq 1 ] && ! git -C "$root" cat-file -e "${BASE_REF}:${self_path}" 2>/dev/null; then
      echo "FAIL: verifier '$self_path' does not exist on base '$BASE_REF' — commit the verifier on the base branch before starting the spec branch"
      exit 1
    fi
  fi
  if ! tracked="$(git -C "$root" diff --no-renames --name-only "$BASE_REF" 2>/dev/null)"; then
    echo "FAIL: git diff against '$BASE_REF' failed"
    exit 1
  fi
  if ! untracked="$(git -C "$root" ls-files --others --exclude-standard 2>/dev/null)"; then
    echo "FAIL: git ls-files failed"
    exit 1
  fi
  if ! ignored="$(git -C "$root" ls-files --others --ignored --exclude-standard 2>/dev/null)"; then
    echo "FAIL: git ls-files --ignored failed"
    exit 1
  fi
  changed="$(printf '%s\n%s\n%s\n' "$tracked" "$untracked" "$ignored" | sort -u | awk 'NF')"
  while IFS= read -r file; do
    [ -n "$file" ] || continue
    while IFS= read -r fence; do
      [ -n "$fence" ] || continue
      if fence_matches "$file" "$fence"; then
        echo "FAIL: fenced path changed: $file"
        exit 1
      fi
    done <<< "$FENCED_PATHS"
  done <<< "$changed"
}

# check_guards — every guard-metric command must stay green.
check_guards() {
  local cmd
  while IFS= read -r cmd; do
    [ -n "$cmd" ] || continue
    if ! bash -c "$cmd"; then
      echo "FAIL: guard metric failed: $cmd"
      exit 1
    fi
  done <<< "$GUARD_COMMANDS"
}

# check_primary_metric — measure and compare the primary metric. Empty or
# non-numeric output is never coerced to 0; it fails as NOT YET.
check_primary_metric() {
  local metric ok
  if ! metric="$(bash -c "$METRIC_CMD")"; then
    echo "NOT YET"
    exit 1
  fi
  metric="$(printf '%s\n' "$metric" | awk 'NR == 1 { gsub(/[[:space:]]/, ""); print }')"
  if ! [[ "$metric" =~ ^-?[0-9]+(\.[0-9]+)?$ ]]; then
    echo "FAIL: metric command produced an empty or non-numeric value ('$metric')"
    echo "NOT YET"
    exit 1
  fi
  if ! [[ "$THRESHOLD" =~ ^-?[0-9]+(\.[0-9]+)?$ ]]; then
    echo "FAIL: THRESHOLD must be numeric ('$THRESHOLD')"
    echo "NOT YET"
    exit 1
  fi
  if [ "$LOWER_IS_BETTER" = "1" ]; then
    ok="$(awk -v m="$metric" -v t="$THRESHOLD" 'BEGIN { print (m + 0 < t + 0) ? 1 : 0 }')"
  elif [ "$LOWER_IS_BETTER" = "0" ]; then
    ok="$(awk -v m="$metric" -v t="$THRESHOLD" 'BEGIN { print (m + 0 > t + 0) ? 1 : 0 }')"
  else
    echo "FAIL: LOWER_IS_BETTER must be 1 or 0 ('$LOWER_IS_BETTER')"
    exit 1
  fi
  if [ "$ok" = "1" ]; then
    echo "GOAL MET"
    exit 0
  fi
  echo "NOT YET"
  exit 1
}

check_fences
check_guards
check_primary_metric

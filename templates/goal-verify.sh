#!/usr/bin/env bash
set -euo pipefail

# Goal verifier template — copy into the consuming repo and configure the
# commands below. Main sequence, in this fixed order:
#   1. fences      — fail before guards/metric if a fenced path changed
#   2. guards      — fail before the primary metric if a guard metric fails
#   3. primary     — measure the metric; print GOAL MET or NOT YET
#
# Every setting is overridable from the environment for local/test runs.

BASE_REF="${GOAL_FENCE_BASE_REF:-${BASE_REF:-main}}"
FENCED_PATHS="${FENCED_PATHS:-scripts/goal-verify.sh}"
GUARD_COMMANDS="${GUARD_COMMANDS:-${GUARD_CMD:-true}}"
METRIC_CMD="${METRIC_CMD:-echo 0}"
THRESHOLD="${THRESHOLD:-200}"
LOWER_IS_BETTER="${LOWER_IS_BETTER:-1}"

# check_fences — any changed (tracked vs base ref, or untracked) file matching
# a fenced path/glob prints FAIL: and exits non-zero.
check_fences() {
  local changed file fence matched
  if ! git rev-parse --verify --quiet "${BASE_REF}^{commit}" >/dev/null 2>&1; then
    echo "FAIL: cannot resolve fence base ref '${BASE_REF}'"
    exit 1
  fi
  changed="$(git diff --name-only "$BASE_REF" 2>/dev/null || true)
$(git ls-files --others --exclude-standard 2>/dev/null || true)"
  while IFS= read -r file; do
    [ -n "$file" ] || continue
    while IFS= read -r fence; do
      [ -n "$fence" ] || continue
      fence="${fence#./}"
      matched=0
      case "$fence" in
        */) [[ "$file" == "$fence"* ]] && matched=1 ;;
        *) [[ "$file" == $fence ]] && matched=1 ;;
      esac
      if [ "$matched" -eq 1 ]; then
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

# check_primary_metric — measure and compare the primary metric.
check_primary_metric() {
  local metric ok
  if ! metric="$(bash -c "$METRIC_CMD")"; then
    echo "NOT YET"
    exit 1
  fi
  metric="$(printf '%s\n' "$metric" | head -1 | tr -d '[:space:]')"
  if [ "$LOWER_IS_BETTER" = "1" ]; then
    ok="$(awk -v m="$metric" -v t="$THRESHOLD" 'BEGIN { print (m + 0 < t + 0) ? 1 : 0 }')"
  else
    ok="$(awk -v m="$metric" -v t="$THRESHOLD" 'BEGIN { print (m + 0 > t + 0) ? 1 : 0 }')"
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

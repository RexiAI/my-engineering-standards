#!/bin/bash
# check-capability-env.sh — Validate the per-machine capability declaration
# (spec 046).
#
# The spec pipeline reads two abstract capability classes from the environment:
# SPEC_IMPLEMENTER_CLASS and SPEC_VERIFIER_CLASS. They live in a committed
# example (defaults `unknown`) and a gitignored per-machine override. This gate
# proves the committed side is honest:
#
#   - the example defines exactly the two keys, each once, with a value from
#     the closed set frontier | standard | small | unknown;
#   - the example carries no vendor or model id and no assignment value with a
#     path separator (values are abstract classes, not model ids);
#   - the real file is gitignored, is not tracked, and the example stays
#     trackable.
#
# Usage:
#   scripts/check-capability-env.sh [ROOT]
#   scripts/check-capability-env.sh --self-test
# ROOT defaults to the repo root (parent of scripts/).
#
# Exit codes:
#   0 — every check passes
#   1 — at least one finding; each prints `FAIL AC-046-<NN> — <path>: <reason>`
#   2 — a required tool or fixture is missing (never a silent PASS)
#
# The script is read-only: it never modifies a file.
#
# Standards reference:
#   docs/adr/0031-one-agent-per-task.md
set -euo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
NC='\033[0m'

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SELF="$SCRIPT_DIR/$(basename "${BASH_SOURCE[0]}")"
EXAMPLE_REL="config/capability.local.env.example"
REAL_REL="config/capability.local.env"
VALID_CLASSES="frontier|standard|small|unknown"
VENDOR_RE="deep""seek|anthro""pic|open""ai|gem""ini|gp""t-|clau""de-"

VIOLATIONS=0

fail() { # fail <AC-NN> <path> <reason>
  echo "FAIL AC-046-$1 — $2: $3"
  VIOLATIONS=$((VIOLATIONS + 1))
}

# assignments <file> — every `KEY=value` line, ignoring comments and blanks.
assignments() {
  grep -E '^[A-Za-z_][A-Za-z0-9_]*=' "$1" 2>/dev/null || true
}

# check_keys <example> <label> — exactly the two capability keys, each once.
check_keys() {
  local example="$1" label="$2" keys key count
  keys="$(assignments "$example" | cut -d= -f1)"
  while IFS= read -r key; do
    [ -n "$key" ] || continue
    case "$key" in
      SPEC_IMPLEMENTER_CLASS|SPEC_VERIFIER_CLASS) ;;
      *) fail 05 "$label" "unexpected capability key '$key' (only SPEC_IMPLEMENTER_CLASS and SPEC_VERIFIER_CLASS are allowed)" ;;
    esac
  done <<< "$keys"
  for key in SPEC_IMPLEMENTER_CLASS SPEC_VERIFIER_CLASS; do
    count="$(printf '%s\n' "$keys" | grep -cx "$key" || true)"
    if [ "$count" -ne 1 ]; then
      fail 05 "$label" "$key must be defined exactly once (found $count)"
    fi
  done
}

# check_values <file> <label> — every assignment value is in the closed set.
check_values() {
  local file="$1" label="$2" key value
  while IFS='=' read -r key value; do
    [ -n "$key" ] || continue
    case "$value" in
      frontier|standard|small|unknown) ;;
      *) fail 05 "$label" "value '$value' for $key is outside the closed set ($VALID_CLASSES)" ;;
    esac
  done < <(assignments "$file")
}

# check_no_vendor <example> <label> — no vendor or model id anywhere.
check_no_vendor() {
  local text
  text="$(assignments "$1")"
  if grep -Eiq "$VENDOR_RE" "$1"; then
    fail 06 "$2" "vendor or model token present (no vendor or model id belongs in the capability example)"
  fi
  if grep -qE '^[A-Za-z_][A-Za-z0-9_]*=.*/' <<< "$text"; then
    fail 06 "$2" "an assignment value contains '/'; values must be abstract classes, not model ids"
  fi
}

# check_git_rules <root> — real file ignored and untracked; example trackable.
check_git_rules() {
  local root="$1"
  if ! grep -qxF "$REAL_REL" "$root/.gitignore" 2>/dev/null; then
    fail 07 ".gitignore" "does not list $REAL_REL"
  fi
  if ! git -C "$root" check-ignore -q -- "$REAL_REL" 2>/dev/null; then
    fail 07 "$REAL_REL" "is not ignored by git (git check-ignore failed)"
  fi
  if git -C "$root" ls-files --error-unmatch -- "$REAL_REL" >/dev/null 2>&1; then
    fail 07 "$REAL_REL" "is tracked by git; the real capability file must never be committed"
  fi
  if git -C "$root" check-ignore -q -- "$EXAMPLE_REL" 2>/dev/null; then
    fail 07 "$EXAMPLE_REL" "is ignored by git; the committed example must stay trackable"
  fi
}

# run_checks <root> — 0 clean, 1 findings, 2 missing tool or fixture.
run_checks() {
  local root="$1" example real
  example="$root/$EXAMPLE_REL"
  real="$root/$REAL_REL"
  VIOLATIONS=0
  for tool in git grep cut; do
    if ! command -v "$tool" >/dev/null 2>&1; then
      echo "ERROR: required tool not found: $tool" >&2
      return 2
    fi
  done
  if [ ! -f "$example" ]; then
    echo "ERROR: required fixture missing: $example" >&2
    return 2
  fi
  if ! git -C "$root" rev-parse --git-dir >/dev/null 2>&1; then
    echo "ERROR: required fixture missing: $root is not a git work tree" >&2
    return 2
  fi
  check_keys "$example" "$EXAMPLE_REL"
  check_values "$example" "$EXAMPLE_REL"
  check_no_vendor "$example" "$EXAMPLE_REL"
  if [ -f "$real" ]; then
    check_values "$real" "$REAL_REL"
  fi
  check_git_rules "$root"
  [ "$VIOLATIONS" -eq 0 ]
}

# self_test — prove the gate bites on every finding class, on fixtures.
self_test() {
  local work="" pass=0 fail_count=0
  work="$(mktemp -d "${TMPDIR:-/tmp}/capability-env.XXXXXX")"
  # shellcheck disable=SC2064
  trap "rm -rf '$work'" EXIT

  mk_fixture() { # mk_fixture <dir> — clean capability fixture in its own repo
    local dir="$1"
    mkdir -p "$dir/config"
    printf '%s\n' \
      'SPEC_IMPLEMENTER_CLASS=unknown' \
      'SPEC_VERIFIER_CLASS=unknown' > "$dir/$EXAMPLE_REL"
    printf '%s\n' "$REAL_REL" > "$dir/.gitignore"
    git -C "$dir" init -q
  }

  expect_case() { # expect_case <label> <expected-rc> <needle|-> <dir>
    local label="$1" want="$2" needle="$3" dir="$4" out="$work/$1.log" rc=0
    bash "$SELF" "$dir" > "$out" 2>&1 || rc=$?
    if [ "$rc" -ne "$want" ]; then
      echo "SELF-TEST FAIL: $label expected exit $want, got $rc"
      fail_count=$((fail_count + 1))
      return 0
    fi
    if [ "$needle" != "-" ] && ! grep -qF -- "$needle" "$out"; then
      echo "SELF-TEST FAIL: $label output does not name '$needle'"
      fail_count=$((fail_count + 1))
      return 0
    fi
    echo "ok: $label -> exit $rc"
    pass=$((pass + 1))
  }

  mk_fixture "$work/clean"
  expect_case clean 0 PASS "$work/clean"

  mk_fixture "$work/bad-value"
  printf '%s\n' 'SPEC_IMPLEMENTER_CLASS=super' > "$work/bad-value/$EXAMPLE_REL"
  expect_case bad-value 1 'outside the closed set' "$work/bad-value"

  mk_fixture "$work/vendor"
  printf '%s\n' '# deepseek is a vendor name' >> "$work/vendor/$EXAMPLE_REL"
  expect_case vendor 1 'vendor or model token' "$work/vendor"

  mk_fixture "$work/tracked"
  printf '%s\n' 'SPEC_IMPLEMENTER_CLASS=unknown' > "$work/tracked/$REAL_REL"
  git -C "$work/tracked" add -f "$REAL_REL"
  expect_case tracked 1 'is tracked by git' "$work/tracked"

  mk_fixture "$work/missing"
  rm -f "$work/missing/$EXAMPLE_REL"
  expect_case missing 2 'required fixture missing' "$work/missing"

  if [ "$fail_count" -ne 0 ]; then
    echo "SELF-TEST FAIL: $fail_count case(s) failed"
    return 1
  fi
  echo "SELF-TEST PASS: $pass case(s) — closed set, vendor scan, tracking, and missing-fixture failure modes all bite"
  return 0
}

case "${1:-}" in
  --self-test)
    self_test
    ;;
  -h|--help)
    sed -n '3,27p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
    ;;
  *)
    ROOT="${1:-$(dirname "$SCRIPT_DIR")}"
    rc=0
    if run_checks "$ROOT"; then
      echo -e "${GREEN}PASS${NC} check-capability-env: example defines the two abstract classes, real file is ignored and untracked, no vendor token."
      exit 0
    else
      rc=$?
    fi
    if [ "$rc" -eq 2 ]; then
      exit 2
    fi
    echo -e "${RED}✘ check-capability-env: $VIOLATIONS finding(s).${NC}"
    exit 1
    ;;
esac

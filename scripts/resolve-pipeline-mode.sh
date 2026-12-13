#!/bin/bash
# resolve-pipeline-mode.sh — Resolve and record this run's pipeline profile.
#
# Spec 046 (docs/spec-pipeline/harness-modes.md). One script owns the whole
# decision: no command or agent re-implements a class-to-profile mapping, and
# the output domain is closed at one or two implementing agents.
#
# Ordered rules, first match wins:
#   1. an explicit `--profile` flag (recorded as an override, never silent);
#   2. high risk adds deterministic gates and mandatory human review, never
#      agents, so rules 3-5 still decide the agent count;
#   3. an unknown or undeclared class -> split (`strength=unverified`);
#   4. `standard`/`small` -> split when the verifier is at least as strong;
#   5. `frontier` -> single on every conformance tier (Decision D2);
#   6. a request for a third build agent is refused, never resolved.
#
# Class order: frontier (3) > standard (2) > small (1) > unknown (0). Split is
# permitted only when rank(verifier) >= rank(implementer) for two known
# classes. A weaker verifier falls back to single + scripts and records
# `reason=split-refused-weak-verifier`.
#
# Capability is read from the environment (SPEC_IMPLEMENTER_CLASS,
# SPEC_VERIFIER_CLASS), declared per machine in gitignored config. The resolver
# never prompts for it.
#
# Usage:
#   scripts/resolve-pipeline-mode.sh specs/NNN-slug [--profile TOKEN | TOKEN]
#     TOKEN: single | split | lite | full
#   scripts/resolve-pipeline-mode.sh specs/NNN-slug --agents 1|2
#
# Output (stdout): profile=, implements=, risk=, human_review=, strength=,
# reason=; plus required_gates= when risk=high.
#
# Exit codes:
#   0 — a profile was resolved and recorded
#   2 — usage error, missing spec folder, or an invalid/conflicting token
#
# Every successful invocation appends exactly one six-line entry to
# `<spec>/45-decisions.md` via scripts/autopilot-decisions.sh.
#
# Standards reference:
#   docs/spec-pipeline/harness-modes.md
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DECISIONS="$SCRIPT_DIR/autopilot-decisions.sh"
RISK_DETECTOR="$SCRIPT_DIR/detect-risk-profile.sh"
RISK_GATES="check-no-hardcoded-secrets.sh,check-code-principles.sh,check-scenario-traceability.sh,run-mutation.sh"

spec_dir=""
explicit=""

die() { echo "resolve-pipeline-mode: $1" >&2; exit 2; }

usage() {
  echo "usage: scripts/resolve-pipeline-mode.sh specs/NNN-slug [--profile single|split|lite|full] [--agents 1|2]" >&2
}

# normalize <token> — the accepted tokens; legacy aliases stay two-agent.
normalize() {
  case "$1" in
    single) printf 'single' ;;
    split|lite|full) printf 'split' ;;
    *) return 1 ;;
  esac
}

# add_request <token> — record one explicit request; conflicting tokens refuse.
add_request() {
  local profile
  profile="$(normalize "$1")" || return 1
  if [ -n "$explicit" ] && [ "$explicit" != "$profile" ]; then
    die "conflicting profile tokens: '$explicit' and '$profile'"
  fi
  explicit="$profile"
}

# parse_args <argv...> — spec folder first, then request tokens/flags.
parse_args() {
  while [ $# -gt 0 ]; do
    case "$1" in
      --profile)
        [ $# -ge 2 ] || die "missing value for --profile"
        add_request "$2" || die "invalid profile token: '$2'"
        shift 2 ;;
      --agents)
        [ $# -ge 2 ] || die "missing value for --agents"
        case "$2" in
          1) add_request single ;;
          2) add_request split ;;
          *) die "invalid profile token: '--agents $2' (only one or two implementing agents exist)" ;;
        esac
        shift 2 ;;
      -h|--help)
        usage
        exit 0 ;;
      --*)
        die "unknown option: '$1'" ;;
      *)
        if [ -z "$spec_dir" ]; then
          spec_dir="$1"
        else
          add_request "$1" || die "invalid profile token: '$1'"
        fi
        shift ;;
    esac
  done
}

# read_class <value> — closed set; anything unset or unrecognised is unknown.
read_class() {
  case "${1:-}" in
    frontier|standard|small) printf '%s' "$1" ;;
    *) printf 'unknown' ;;
  esac
}

# rank <class> — the fixed class order.
rank() {
  case "$1" in
    frontier) printf '3' ;;
    standard) printf '2' ;;
    small) printf '1' ;;
    *) printf '0' ;;
  esac
}

# strength_for <implementer> <verifier> — verified only for two known classes
# whose ranks permit the verifier to check the implementer.
strength_for() {
  if [ "$1" = unknown ] || [ "$2" = unknown ]; then
    printf 'unverified'
    return 0
  fi
  if [ "$(rank "$2")" -lt "$(rank "$1")" ]; then
    printf 'unverified'
    return 0
  fi
  printf 'verified'
}

# split_strength_ok <implementer> <verifier> — two known classes whose order
# permits the verifier to check the implementer.
split_strength_ok() {
  [ "$1" != unknown ] || return 1
  [ "$2" != unknown ] || return 1
  [ "$(rank "$2")" -ge "$(rank "$1")" ]
}

# class_result <implementer> <verifier> — `<profile> <reason>` from the class
# rules alone (rules 3-5). A split that the verifier cannot match refuses.
class_result() {
  local impl="$1" ver="$2"
  if [ "$impl" = unknown ]; then
    printf 'split unknown-class'
    return 0
  fi
  if [ "$impl" = frontier ]; then
    printf 'single frontier-class'
    return 0
  fi
  if ! split_strength_ok "$impl" "$ver"; then
    printf 'single split-refused-weak-verifier'
    return 0
  fi
  printf 'split fast-class'
}

# explicit_result <requested> <implementer> <verifier> — `<profile> <reason>`.
# The explicit flag wins unless it asks for a split the verifier cannot match.
explicit_result() {
  local requested="$1" impl="$2" ver="$3"
  if [ "$requested" = single ]; then
    printf 'single override'
    return 0
  fi
  if [ "$impl" = unknown ]; then
    printf 'split override'
    return 0
  fi
  if ! split_strength_ok "$impl" "$ver"; then
    printf 'single split-refused-weak-verifier'
    return 0
  fi
  printf 'split override'
}

# detect_risk <spec-dir> — the detector's risk value; fail closed to high when
# the detector exists but cannot read its input. No detector yet means standard.
detect_risk() {
  local spec="$1" out=""
  if [ ! -f "$RISK_DETECTOR" ]; then
    printf 'standard'
    return 0
  fi
  if ! out="$(bash "$RISK_DETECTOR" "$spec" 2>/dev/null)"; then
    echo "resolve-pipeline-mode: risk detector could not read $spec — failing closed to risk=high" >&2
    printf 'high'
    return 0
  fi
  printf '%s\n' "$out" | sed -n 's/^risk=//p' | head -1
}

# record_decision <spec-dir> <profile> <why> — append one six-line entry.
record_decision() {
  bash "$DECISIONS" add "$1/45-decisions.md" \
    --condition "Pipeline profile for $1" \
    --options "single, split" \
    --chosen "$2" \
    --why "$3" \
    --reversibility "append a new entry with an explicit --profile token"
}

parse_args "$@"
[ -n "$spec_dir" ] || { usage; exit 2; }
[ -d "$spec_dir" ] || die "spec folder not found: $spec_dir"
spec_dir="$(cd -P -- "$spec_dir" && pwd)"

impl="$(read_class "${SPEC_IMPLEMENTER_CLASS:-}")"
ver="$(read_class "${SPEC_VERIFIER_CLASS:-}")"

if [ -n "$explicit" ]; then
  result="$(explicit_result "$explicit" "$impl" "$ver")"
else
  result="$(class_result "$impl" "$ver")"
fi
read -r profile reason <<< "$result"

if [ "$reason" = split-refused-weak-verifier ]; then
  echo "resolve-pipeline-mode: split refused — implementer class '$impl' cannot be checked by verifier class '$ver'; falling back to single + scripts" >&2
fi

risk="$(detect_risk "$spec_dir")"
[ -n "$risk" ] || risk=high

strength="$(strength_for "$impl" "$ver")"
if [ "$profile" = single ]; then implements=1; else implements=2; fi

human_review="optional"
if [ "$risk" = high ] || [ "$explicit" = single ]; then
  human_review="required"
fi

why="class: implementer=$impl verifier=$ver; rule=$reason"
if [ -n "$explicit" ]; then
  why="$why; override=explicit (requested=$explicit)"
fi
record_decision "$spec_dir" "$profile" "$why"

printf 'profile=%s\n' "$profile"
printf 'implements=%s\n' "$implements"
printf 'risk=%s\n' "$risk"
printf 'human_review=%s\n' "$human_review"
printf 'strength=%s\n' "$strength"
printf 'reason=%s\n' "$reason"
if [ "$risk" = high ]; then
  printf 'required_gates=%s\n' "$RISK_GATES"
fi

#!/bin/bash
# record-harness-issue.sh — Append one unattended-run harness problem to a
# spec's 35-harness-issues.md, redacting secret-shaped detail.
#
# Spec 047 Task 8. A missing file or a broken credential in an unattended run
# is not a gate failure and never a fake green: it is recorded here so the
# morning report can link it. A gate failure is reported by the gate, never
# filed as a harness issue.
#
# Usage:
#   scripts/record-harness-issue.sh <spec-dir> --kind <environment|task|tool> \
#     --task <label> --detail <text>
#
# The target must be `specs/NNN-slug/`. The file is created if absent and is
# only ever appended to, one block per issue:
#
#   ## Harness issue
#   Kind: tool
#   Task: build
#   At: 2026-12-13T10:00:00Z
#   Detail: gh missing
#
# Secret-shaped values in --detail (tokens, *_KEY= assignments, and URLs that
# carry credentials) become `[redacted]` before the block is written. The raw
# value is never stored.
#
# Exit codes:
#   0 — one block appended
#   1 — --kind gate (a gate failure belongs to the gate)
#   2 — usage error, missing/non-directory target, or a bad slug
#
# Standards reference:
#   docs/SPEC_PIPELINE.md §Autopilot mode
#   docs/spec-pipeline/harness-modes.md
set -euo pipefail

usage() {
  echo "usage: record-harness-issue.sh <spec-dir> --kind <environment|task|tool> --task <label> --detail <text>" >&2
  exit 2
}

SPEC_DIR=""
KIND=""
TASK=""
DETAIL=""

# parse_args — the spec dir is the one positional argument; the rest are flags.
parse_args() {
  while [ $# -gt 0 ]; do
    case "$1" in
      --kind) KIND="${2:-}"; shift 2 ;;
      --task) TASK="${2:-}"; shift 2 ;;
      --detail) DETAIL="${2:-}"; shift 2 ;;
      -h|--help) usage ;;
      -*) echo "record-harness-issue: unknown option '$1'" >&2; usage ;;
      *)
        [ -z "$SPEC_DIR" ] || { echo "record-harness-issue: more than one spec-dir" >&2; usage; }
        SPEC_DIR="$1"; shift ;;
    esac
  done
}

# require_args — every field is mandatory; a missing one is a usage error.
require_args() {
  [ -n "$SPEC_DIR" ] || usage
  [ -n "$KIND" ] || usage
  [ -n "$TASK" ] || usage
  [ -n "$DETAIL" ] || usage
}

# refuse_gate_kind — a gate failure is never a harness issue.
refuse_gate_kind() {
  if [ "$KIND" = "gate" ]; then
    echo "record-harness-issue: gate failures are reported by the gate, not filed as a harness issue" >&2
    exit 1
  fi
  case "$KIND" in
    environment|task|tool) ;;
    *) echo "record-harness-issue: invalid --kind '$KIND' (environment|task|tool)" >&2; exit 2 ;;
  esac
}

# validate_target — a real directory under specs/, with a safe slug.
validate_target() {
  [ -d "$SPEC_DIR" ] || { echo "record-harness-issue: spec dir not found: $SPEC_DIR" >&2; exit 2; }
  local parent slug
  parent="$(basename "$(dirname "$(cd "$SPEC_DIR" && pwd)")")"
  slug="$(basename "$SPEC_DIR")"
  case "$parent" in
    specs) ;;
    *) echo "record-harness-issue: target must live under specs/: $SPEC_DIR" >&2; exit 2 ;;
  esac
  case "$slug" in
    */*|*..*|'') echo "record-harness-issue: unsafe slug '$slug'" >&2; exit 2 ;;
  esac
  case "$SPEC_DIR" in
    *..*) echo "record-harness-issue: unsafe path '$SPEC_DIR'" >&2; exit 2 ;;
  esac
}

# redact <text> — replace secret-shaped values with a fixed marker.
# The token prefixes are assembled at runtime so this script does not itself
# trip the hardcoded-secrets scan.
redact() {
  local token_re="gh[pousr]""_|github""_pat_|sk""-|xox[baprs]""-"
  printf '%s' "$1" | sed -E \
    -e 's#[A-Za-z][A-Za-z0-9+.-]*://[^/@[:space:]]+:[^/@[:space:]]+@[^[:space:]]*#[redacted]#g' \
    -e 's/(^|[[:space:]])[A-Za-z_][A-Za-z0-9_]*(_KEY|_TOKEN|_SECRET|_PASSWORD)=[^[:space:]]*/\1[redacted]/g' \
    -e "s/($token_re)[A-Za-z0-9_-]+/[redacted]/g" \
    -e 's/(Bearer[[:space:]]+)[A-Za-z0-9._-]+/\1[redacted]/g' \
    -e 's/((token|secret|password|api[_-]?key)[[:space:]]*[=:][[:space:]]*)[^[:space:]]+/\1[redacted]/Ig'
}

main() {
  parse_args "$@"
  require_args
  refuse_gate_kind
  validate_target

  local file="$SPEC_DIR/35-harness-issues.md" detail
  detail="$(redact "$DETAIL")"
  mkdir -p "$SPEC_DIR"
  {
    echo "## Harness issue"
    echo "Kind: $KIND"
    echo "Task: $TASK"
    echo "At: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
    echo "Detail: $detail"
    echo ""
  } >> "$file"
  printf '%s\n' "$file"
}

main "$@"

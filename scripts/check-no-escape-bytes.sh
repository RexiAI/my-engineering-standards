#!/bin/bash
# check-no-escape-bytes.sh — Fail when a git-tracked file under docs/changes/
# or specs/ contains an ESC (0x1B) byte (spec 057).
#
# ANSI colour codes leak into archived evidence when gate output is pasted
# verbatim; scripts/archive-spec.sh strips them, this gate catches the rest.
# Only tracked files are scanned, so untracked local scratch is not policed.
#
# Usage:
#   scripts/check-no-escape-bytes.sh [ROOT]
#
# Exit codes:
#   0 — no scanned file contains an ESC byte
#   1 — at least one tracked file contains an ESC byte (paths are printed)
set -euo pipefail

ROOT="${1:-.}"
cd "$ROOT"

offenders=0
while IFS= read -r -d '' path; do
  [ -f "$path" ] || continue
  if LC_ALL=C grep -q $'\033' -- "$path"; then
    echo "ESC byte (0x1B) found in $path" >&2
    offenders=$((offenders + 1))
  fi
done < <(git ls-files -z -- docs/changes specs)

if [ "$offenders" -gt 0 ]; then
  echo "FAIL: $offenders tracked file(s) contain ESC bytes" >&2
  exit 1
fi
echo "PASS: no ESC bytes in tracked docs/changes/ or specs/ files"

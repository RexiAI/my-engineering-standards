#!/bin/bash
# guard-env.sh — Refuse to commit the real per-machine env files.
#
# The per-machine files (config/agent.local.env, config/capability.local.env)
# must never reach git: they hold real token values and machine-specific
# capability declarations. The committed examples
# (config/agent.local.env.example, config/capability.local.env.example) carry
# placeholders only and are always trackable. This guard is the enforcement
# point of record:
#   - default mode (CI): refuses when a real file is TRACKED — a forced-add or
#     a previously-committed real file. Runs in self-ci on every push/PR.
#   - --staged mode (pre-commit hook): refuses when a real file is STAGED.
#     Child repos wire it into .githooks/pre-commit per docs/GIT_WORKFLOW.md
#     §Git Hooks (git config core.hooksPath .githooks).
#
# Usage:
#   scripts/guard-env.sh [--staged] [REPO_ROOT]
# REPO_ROOT defaults to the current directory (git resolves the enclosing repo;
# CI and pre-commit hooks both run from the repo root). Pass a scratch repo's
# root to check it in isolation without touching the caller's repo (selftest).
#
# Exit codes:
#   0 — no real env file in the scanned set (brief PASS lines)
#   1 — a real file is present in the scanned set (message names the path)
set -euo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
NC='\033[0m'

REAL_ENV_FILES=(
  "config/agent.local.env"
  "config/capability.local.env"
)

guard_env_main() {
  local MODE=tracked ROOT="" arg files hint mode_word real_env
  for arg in "$@"; do
    case "$arg" in
      --staged)
        MODE=staged
        ;;
      *)
        if [ -z "$ROOT" ]; then
          ROOT="$arg"
        else
          echo "usage: guard-env.sh [--staged] [REPO_ROOT]" >&2
          exit 2
        fi
        ;;
    esac
  done
  ROOT="${ROOT:-$(pwd)}"

  if [ "$MODE" = staged ]; then
    files="$(git -C "$ROOT" diff --cached --name-only --diff-filter=ACMRT)"
    mode_word=staged
  else
    files="$(git -C "$ROOT" ls-files)"
    mode_word=tracked
  fi

  # Here-string, not `printf '%s\n' "$files" | grep -qx`: under `set -o pipefail`
  # grep -q exits at the first match, the writer takes SIGPIPE, and a *present*
  # path reads as absent — a security gate silently passing a committed env file.
  # Measured on this repo's 614 tracked paths: ~1 false negative per 100 runs.
  for real_env in "${REAL_ENV_FILES[@]}"; do
    if grep -qx "$real_env" <<< "$files"; then
      if [ "$MODE" = staged ]; then
        hint="Unstage it (git reset $real_env) before committing."
      else
        hint="Remove it from tracking (git rm --cached $real_env); the .gitignore rule keeps it out from then on."
      fi
      echo -e "${RED}FAIL${NC} guard-env: $real_env is $mode_word — the real env file must never be committed. $hint"
      exit 1
    fi
  done

  for real_env in "${REAL_ENV_FILES[@]}"; do
    echo -e "${GREEN}PASS${NC} guard-env: no $real_env in the scanned set ($MODE mode)."
  done
  exit 0
}

guard_env_main "$@"

#!/usr/bin/env bash
# spec-gate-defaults.sh — deterministic defaults for run-spec-build.sh's local
# gates in a child repo (ADR 0037). Replaces hand-written per-machine
# SPEC_TEST_CMD / SPEC_PRINCIPLES_CMD overrides.
#
# Usage (run from the child repo root):
#   scripts/spec-gate-defaults.sh base-ref   # merge-base of HEAD with origin's default branch
#   scripts/spec-gate-defaults.sh test-cmd   # test command for the detected stack
#
# test-cmd detection order (first match wins):
#   pyproject.toml / setup.py / setup.cfg / pytest.ini
#                  → uv run pytest (uv.lock present or uv on PATH),
#                    else .venv/bin/python -m pytest, else python3 -m pytest
#   package.json   → npm test (needs a top-level scripts.test; adds
#                    && npm run test:e2e when scripts."test:e2e" exists;
#                    without scripts.test it falls through to the next rule)
#   go.mod         → go test ./...
#   pom.xml        → mvn -q test       build.gradle(.kts) → ./gradlew test
#   Cargo.toml     → cargo test        scripts/tests/*.bats → bats scripts/tests
# Exit: 0 printed a value; 1 nothing detected; 2 usage.
set -euo pipefail

has_any() { local f; for f in "$@"; do [ -e "$f" ] && return 0; done; return 1; }

python_test_cmd() {
  if [ -f uv.lock ] || command -v uv >/dev/null 2>&1; then echo "uv run pytest"
  elif [ -x .venv/bin/python ]; then echo ".venv/bin/python -m pytest"
  else echo "python3 -m pytest"
  fi
}

# True when top-level package.json "scripts" has key $1.
pkg_has_script() {
  python3 -c 'import json,sys
try: d=json.load(open("package.json")); s=d.get("scripts")
except Exception: sys.exit(1)
sys.exit(0 if isinstance(s,dict) and sys.argv[1] in s else 1)' "$1"
}

node_test_cmd() {
  if pkg_has_script test:e2e; then echo "npm test && npm run test:e2e"; else echo "npm test"; fi
}

test_cmd() {
  if has_any pyproject.toml setup.py setup.cfg pytest.ini; then python_test_cmd
  elif [ -f package.json ] && pkg_has_script test; then node_test_cmd
  elif [ -f go.mod ]; then echo "go test ./..."
  elif [ -f pom.xml ]; then echo "mvn -q test"
  elif has_any build.gradle build.gradle.kts; then echo "./gradlew test"
  elif [ -f Cargo.toml ]; then echo "cargo test"
  elif compgen -G "scripts/tests/*.bats" >/dev/null; then echo "bats scripts/tests"
  else echo "ERROR: no test stack detected; set SPEC_TEST_CMD" >&2; return 1
  fi
}

default_branch() {
  local ref
  if ref=$(git symbolic-ref --quiet refs/remotes/origin/HEAD 2>/dev/null); then
    echo "origin/${ref#refs/remotes/origin/}"; return 0
  fi
  for ref in origin/main origin/master main master; do
    git rev-parse --verify --quiet "$ref^{commit}" >/dev/null && { echo "$ref"; return 0; }
  done
  return 1
}

base_ref() {
  local br
  br=$(default_branch) || { echo "ERROR: no default branch found" >&2; return 1; }
  git merge-base HEAD "$br" 2>/dev/null || { echo "ERROR: no merge-base with $br" >&2; return 1; }
}

case "${1:-}" in
  test-cmd) test_cmd ;;
  base-ref) base_ref ;;
  *) echo "usage: spec-gate-defaults.sh <test-cmd|base-ref>" >&2; exit 2 ;;
esac

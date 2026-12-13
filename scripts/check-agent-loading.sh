#!/usr/bin/env bash
# check-agent-loading.sh — Prove the four pipeline agents have an OpenCode-
# loadable surface that references the canonical Antigravity prompt (ADR 0033).
#
# ADR 0030: OpenCode rejects an agent whose `tools:` key is a YAML list, while
# Antigravity requires that list on every write-capable subagent. The canonical
# prompt stays in agents/<name>.md; opencode.json (and the child bridge) define
# the same agent with a `{file:...}` prompt reference and the permission rules
# copied from the canonical frontmatter.
#
# Checks, per agent:
#   - opencode.json has an agent entry whose prompt is exactly
#     `{file:agents/<name>.md}` and whose body extraction is empty;
#   - templates/opencode.json.bridge has `{file:.standards/agents/<name>.md}`;
#   - the canonical file still has `tools:` as a list, `subagent: true`,
#     `mainAgent: false`, and no `model:` key;
#   - the config definition has no `tools:` key and keeps its
#     `{env:SPEC_*_MODEL}` model reference;
#   - every permission rule in the canonical frontmatter exists with the same
#     value in the config definition (full parity, not overlap).
#
# Usage:
#   scripts/check-agent-loading.sh [ROOT]
#   scripts/check-agent-loading.sh --self-test
#   scripts/check-agent-loading.sh --runtime <opencode-binary>
#   scripts/check-agent-loading.sh --runtime-auto
#
# Exit codes:
#   0 — clean (or the self-test proved both fixtures)
#   1 — at least one finding; prints `FAIL AC-047-<NN> — <path>: <reason>`
#   2 — a required tool or fixture is missing
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEFAULT_ROOT="$(dirname "$SCRIPT_DIR")"
AGENTS=(spec-specifier spec-builder spec-verifier spec-pr-opener)

usage() {
  echo "usage: check-agent-loading.sh [ROOT] | --self-test | --runtime <opencode-binary> | --runtime-auto" >&2
}

command -v python3 >/dev/null 2>&1 || { echo "check-agent-loading: python3 not found" >&2; exit 2; }
python3 -c 'import yaml' >/dev/null 2>&1 || { echo "check-agent-loading: PyYAML not found" >&2; exit 2; }

# structural_gate ROOT — prints findings and exits 0/1 (2 on missing fixture).
structural_gate() {
  python3 - "$1" "${AGENTS[@]}" <<'PY'
import json
import os
import sys

root = os.path.abspath(sys.argv[1])
agents = sys.argv[2:]
violations = []
missing = []


def fail(ac, path, reason):
    violations.append(f"FAIL {ac} — {path}: {reason}")


def load_json(path):
    if not os.path.isfile(path):
        missing.append(path)
        return None
    try:
        with open(path, encoding="utf-8") as fh:
            return json.load(fh)
    except Exception as exc:
        fail("AC-047-43", path, f"invalid JSON: {exc}")
        return None


def parse_permission(path):
    """Parse the nested permission map with PyYAML (available in CI)."""
    import yaml
    with open(path, encoding="utf-8") as fh:
        text = fh.read()
    if not text.startswith("---\n"):
        return None
    end = text.find("\n---\n", 4)
    if end == -1:
        return None
    return yaml.safe_load(text[4:end]) or {}


def prompt_body(value):
    if isinstance(value, str) and value.startswith("{file:") and value.endswith("}"):
        return ""
    return "" if value is None else str(value)


repo_cfg = load_json(os.path.join(root, "opencode.json"))
bridge = load_json(os.path.join(root, "templates", "opencode.json.bridge"))

for name in agents:
    canonical = os.path.join(root, "agents", f"{name}.md")
    if not os.path.isfile(canonical):
        missing.append(canonical)
        continue
    fm = parse_permission(canonical)
    if fm is None:
        fail("AC-047-44", canonical, "malformed frontmatter")
        continue

    if fm.get("subagent") is not True:
        fail("AC-047-44", canonical, "subagent: true missing")
    if fm.get("mainAgent") is not False:
        fail("AC-047-44", canonical, "mainAgent: false missing")
    if not isinstance(fm.get("tools"), list) or not fm.get("tools"):
        fail("AC-047-44", canonical, "Antigravity tools list missing")
    if "model" in fm:
        fail("AC-047-44", canonical, "carries a model: key (ADR 0011)")

    for cfg, label, ref in (
        (repo_cfg, "opencode.json", f"{{file:agents/{name}.md}}"),
        (bridge, "templates/opencode.json.bridge", f"{{file:.standards/agents/{name}.md}}"),
    ):
        if cfg is None:
            continue
        entry = (cfg.get("agent") or {}).get(name)
        if not isinstance(entry, dict):
            fail("AC-047-44", label, f"no OpenCode-loadable definition for {name}")
            continue
        if entry.get("prompt") != ref:
            fail("AC-047-44", label, f"{name} prompt is not the canonical reference {ref}")
        if prompt_body(entry.get("prompt")):
            fail("AC-047-44", label, f"{name} definition carries an inline prompt body")
        if "tools" in entry:
            fail("AC-047-44", label, f"{name} definition declares tools (may be a YAML list)")
        model = entry.get("model")
        if not (isinstance(model, str) and model.startswith("{env:SPEC_") and model.endswith("_MODEL}")):
            fail("AC-047-44", label, f"{name} model is not an {{env:SPEC_*_MODEL}} reference")

        want = fm.get("permission") or {}
        got = entry.get("permission")
        if got != want:
            fail("AC-047-45", label, f"{name} permission rules are not key-for-key parity with the canonical frontmatter")
        want_flat = {f"{scope}.{k}": v for scope, rules in want.items() for k, v in (rules or {}).items()}
        got_flat = {f"{scope}.{k}": v for scope, rules in (got or {}).items() for k, v in (rules or {}).items()}
        for key, value in want_flat.items():
            if got_flat.get(key) != value:
                fail("AC-047-45", label, f"{name} missing or changed permission rule {key}={value}")

if missing:
    for path in missing:
        print(f"check-agent-loading: required fixture missing: {path}", file=sys.stderr)
    sys.exit(2)
for line in violations:
    print(line)
print("PASS — four agents have a canonical prompt reference and full permission parity", file=sys.stdout)
sys.exit(1 if violations else 0)
PY
}

# runtime_gate BIN — run the pinned binary's agent introspection.
runtime_gate() {
  local bin="$1"
  [ -x "$bin" ] || { echo "check-agent-loading: runtime binary not found: $bin" >&2; exit 2; }
  local work; work="$(mktemp -d)"
  local rc=0
  # Hermetic probe: load the committed placeholder roster so every
  # {env:SPEC_*_MODEL} resolves. The per-machine override is not required.
  set -a
  # shellcheck disable=SC1091
  . "$DEFAULT_ROOT/config/model.local.env.example"
  set +a
  cp "$DEFAULT_ROOT/opencode.json" "$work/opencode.json"
  mkdir -p "$work/agents"
  cp "$DEFAULT_ROOT"/agents/*.md "$work/agents/"
  local name out
  for name in "${AGENTS[@]}"; do
    if out="$(cd "$work" && "$bin" debug agent "$name" --pure 2>&1)" \
       && grep -qF "\"$name\"" <<<"$out"; then
      echo "PASS AC-047-42 — $name loads in the pinned runtime"
    else
      echo "FAIL AC-047-42 — $work/opencode.json: $name did not load"
      printf '%s\n' "$out" | sed 's/^/  /'
      rc=1
    fi
  done
  # the negative control: a tools-list-only definition with no OpenCode surface
  mkdir -p "$work/.opencode/agents"
  cat > "$work/.opencode/agents/tools-only.md" <<'MD'
---
name: tools-only
subagent: true
mainAgent: false
tools: [read_file, edit_file]
mode: subagent
---
Body.
MD
  if (cd "$work" && "$bin" debug agent tools-only --pure >/dev/null 2>&1); then
    echo "FAIL AC-047-43 — $work: a tools-list-only definition was loadable"
    rc=1
  else
    echo "PASS AC-047-43 — a tools-list-only definition is not loadable"
  fi
  rm -rf "$work"
  return "$rc"
}

self_test() {
  local work rc=0
  work="$(mktemp -d)"
  cp -r "$DEFAULT_ROOT/agents" "$DEFAULT_ROOT/opencode.json" "$work/"
  mkdir -p "$work/templates"
  cp "$DEFAULT_ROOT/templates/opencode.json.bridge" "$work/templates/"
  if structural_gate "$work" >/dev/null 2>&1; then
    echo "SELF-TEST PASS: config-reference fixture accepted"
  else
    echo "SELF-TEST FAIL: config-reference fixture rejected"
    rc=1
  fi

  local neg="$work/neg"
  mkdir -p "$neg/agents" "$neg/templates"
  cp "$DEFAULT_ROOT"/agents/*.md "$neg/agents/"
  printf '%s\n' '{"agent":{}}' > "$neg/opencode.json"
  printf '%s\n' '{"agent":{}}' > "$neg/templates/opencode.json.bridge"
  if structural_gate "$neg" >/dev/null 2>&1; then
    echo "SELF-TEST FAIL: tools-list-only definition with no OpenCode surface was accepted"
    rc=1
  else
    echo "SELF-TEST PASS: tools-list-only definition with no OpenCode surface rejected"
  fi

  # missing fixture is exit 2, not a finding
  local miss="$work/miss"
  mkdir -p "$miss"
  structural_gate "$miss" >/dev/null 2>&1 && { echo "SELF-TEST FAIL: missing fixture did not exit 2"; rc=1; } || {
    [ "$?" -eq 2 ] || { echo "SELF-TEST FAIL: missing fixture exited non-2"; rc=1; }
  }
  rm -rf "$work"
  return "$rc"
}

case "${1:-}" in
  --self-test) self_test ;;
  --runtime)
    [ -n "${2:-}" ] || { usage; exit 2; }
    runtime_gate "$2" ;;
  --runtime-auto)
    if command -v opencode >/dev/null 2>&1; then
      runtime_gate "$(command -v opencode)"
    else
      echo "SKIP — no OpenCode binary on PATH; the self-ci job installs the pinned binary and runs the blocking probe."
      exit 0
    fi ;;
  -h|--help) sed -n '2,40s/^# \{0,1\}//p' "$0"; exit 0 ;;
  *)
    ROOT="${1:-$DEFAULT_ROOT}"
    [ -d "$ROOT" ] || { echo "check-agent-loading: directory not found: $ROOT" >&2; exit 2; }
    structural_gate "$ROOT" ;;
esac

#!/usr/bin/env bash
# check-opencode-bridge.sh — verify a child repo's opencode.json can run the
# spec pipeline (ADR 0037). run-spec-build.sh invokes `opencode run --agent
# spec-specifier` and `--agent spec-builder`; a bridge copied before ADR 0035
# lists the retired agents and lacks spec-builder, so the driver failed with
# "Agent not found" only after the build had started.
#
# Usage: scripts/check-opencode-bridge.sh [<path/to/opencode.json>]
#        (default: ./opencode.json). Runs as run-spec-build.sh preflight and
#        as a child-CI step.
# Fails when:
#   - the file is missing or not valid JSON
#   - a required agent (spec-specifier, spec-builder) is not defined
#   - a retired pipeline agent is still defined
#   - an agent prompt `{file:...}` points at a file that does not exist
# Exit: 0 ok; 1 findings; 2 usage.
set -euo pipefail

[ "$#" -le 1 ] || { echo "usage: check-opencode-bridge.sh [opencode.json]" >&2; exit 2; }
CONFIG="${1:-opencode.json}"
FIX="fix: cp .standards/templates/opencode.json.bridge opencode.json (then re-add any project-only agents)"

if [ ! -f "$CONFIG" ]; then
  echo "FAIL: $CONFIG not found — the spec pipeline cannot load its agents"
  echo "$FIX"
  exit 1
fi

python3 - "$CONFIG" "$FIX" <<'PY'
import json, os, re, sys

path, fix = sys.argv[1], sys.argv[2]
REQUIRED = ["spec-specifier", "spec-builder"]
RETIRED = ["spec-pipeline", "spec-verifier", "spec-pr-opener", "spec-coder",
           "spec-refactorer", "spec-architect", "spec-deployer",
           "spec-mutation-runner", "spec-ux"]
try:
    with open(path) as fh:
        cfg = json.load(fh)
except ValueError as exc:
    print(f"FAIL: {path} is not valid JSON: {exc}")
    print(fix)
    sys.exit(1)

agents = cfg.get("agent") or {}
base = os.path.dirname(os.path.abspath(path))
findings = [f"required agent '{a}' is not defined" for a in REQUIRED if a not in agents]
findings += [f"retired agent '{a}' is still defined (ADR 0035)" for a in RETIRED if a in agents]
for name, spec in sorted(agents.items()):
    prompt = spec.get("prompt", "") if isinstance(spec, dict) else ""
    m = re.fullmatch(r"\{file:(.+)\}", prompt or "")
    if m and not os.path.exists(os.path.join(base, m.group(1))):
        findings.append(f"agent '{name}' prompt file '{m.group(1)}' does not exist")

for f in findings:
    print(f"FAIL: {path}: {f}")
if findings:
    print(fix)
    sys.exit(1)
print(f"PASS: {path} defines {', '.join(REQUIRED)} and no retired agents")
PY

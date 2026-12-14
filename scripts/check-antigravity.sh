#!/usr/bin/env bash
# check-antigravity.sh — Mechanical gate for Antigravity symlinked workspace adaptation (ADR 0030).
#
# Verifies:
#   1. .agents/skills.json and .agents/hooks.json exist, parse as JSON, and
#      reference real directories / an executable PreToolUse hook script.
#   2. .agents/agents resolves (symlinked to ../agents in standards repo or
#      ../.standards/agents in child repos, or copied via --copy-agents), and
#      every agent definition (including agents-optional/*.md when present) carries
#      valid Antigravity frontmatter (name, description, subagent: true,
#      `mainAgent: true` for spec-pipeline and `mainAgent: false` for all other agents), NO model: pin (ADR 0011), read-only tools for read-only
#      agents, and explicit tools: [...] for write/command-capable agents.
#   3. .agents/skills/{spec,build,autopilot}/SKILL.md exist and pass Agent Skills
#      frontmatter and line-count rules.
#   4. Live PreToolUse hook contract: antigravity-pretool-guard.sh emits strict
#      protojson and enforces T3 deny, T2 ask, and allow dispositions.
#
# Usage:
#   scripts/check-antigravity.sh [ROOT]
#   scripts/check-antigravity.sh --self-test
#
# Exit codes:
#   0 — all checks pass (or --self-test proves every negative control fails closed)
#   1 — one or more violations found
#   2 — usage or missing-root error
set -euo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
NC='\033[0m'

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEFAULT_ROOT="$(dirname "$SCRIPT_DIR")"

run_gate() { # run_gate ROOT
  local root="$1"
  python3 - "$root" << 'PY'
import json
import os
import subprocess
import sys
import yaml

root = os.path.abspath(sys.argv[1])
agents_dot = os.path.join(root, ".agents")
violations = []

ALLOWED_TOOLS = {
    "read_file",
    "edit_file",
    "write_file",
    "run_command",
    "manage_task",
    "search_web",
}

# Delegation tools: only the orchestrator (spec-pipeline) may — and must — hold
# them. Without invoke_subagent a primary-agent session cannot start the stage
# subagents, and the pipeline's "never do the stage yourself" rule deadlocks it.
ORCHESTRATOR_TOOLS = {"invoke_subagent"}


def fail(msg):
    violations.append(msg)
    print(f"FAIL: {msg}")


def ok(msg):
    print(f"PASS: {msg}")


# 1. Check .agents/skills.json
skills_json_path = os.path.join(agents_dot, "skills.json")
if not os.path.isfile(skills_json_path):
    fail("missing .agents/skills.json")
else:
    try:
        with open(skills_json_path, "r", encoding="utf-8") as fh:
            sdoc = json.load(fh)
        entries = sdoc.get("entries")
        if not isinstance(entries, list) or not entries:
            fail(".agents/skills.json must declare a non-empty 'entries' array")
        else:
            for item in entries:
                rel = item.get("path", "")
                resolved = os.path.join(root, rel)
                if not rel or not os.path.isdir(resolved):
                    fail(f".agents/skills.json entry path does not exist: {rel}")
            ok(".agents/skills.json is valid JSON and all entry paths resolve")
    except Exception as exc:
        fail(f".agents/skills.json invalid JSON: {exc}")

# 2. Check .agents/hooks.json and resolve PreToolUse hook script
hook_bin = None
hooks_json_path = os.path.join(agents_dot, "hooks.json")
if not os.path.isfile(hooks_json_path):
    fail("missing .agents/hooks.json (or dangling symlink)")
else:
    try:
        with open(hooks_json_path, "r", encoding="utf-8") as fh:
            hdoc = json.load(fh)
        guard = hdoc.get("engineering-standards-guard") or {}
        pre = guard.get("PreToolUse") or []
        if not isinstance(pre, list) or not pre:
            fail(".agents/hooks.json missing engineering-standards-guard.PreToolUse")
        else:
            group = pre[0]
            matcher = str(group.get("matcher") or "")
            for required_tool in ("run_command", "edit_file", "write_file"):
                if required_tool not in matcher:
                    fail(f".agents/hooks.json PreToolUse matcher missing '{required_tool}'")
            hooks_list = group.get("hooks") or []
            if not hooks_list:
                fail(".agents/hooks.json PreToolUse group has empty hooks list")
            else:
                candidates = [
                    os.path.join(root, "scripts", "antigravity-pretool-guard.sh"),
                    os.path.join(root, ".standards", "scripts", "antigravity-pretool-guard.sh"),
                ]
                found = next((c for c in candidates if os.path.isfile(c) and os.access(c, os.X_OK)), None)
                if not found:
                    fail(".agents/hooks.json PreToolUse guard script not found or not executable")
                else:
                    hook_bin = found
                    ok(".agents/hooks.json PreToolUse hook resolves to an executable guard script")
    except Exception as exc:
        fail(f".agents/hooks.json invalid JSON: {exc}")


def parse_frontmatter(path):
    with open(path, "r", encoding="utf-8") as fh:
        text = fh.read()
    if not text.startswith("---\n"):
        raise ValueError("missing opening '---'")
    end = text.find("\n---\n", 4)
    if end == -1:
        raise ValueError("missing closing '---'")
    fm = yaml.safe_load(text[4:end]) or {}
    if not isinstance(fm, dict):
        raise ValueError("frontmatter must be a YAML mapping")
    return fm, text.splitlines()


def agent_is_readonly(fm):
    perm = fm.get("permission") or {}
    edit_p = perm.get("edit")
    bash_p = perm.get("bash")
    no_edit = isinstance(edit_p, dict) and not any(v in ("allow", "ask") for v in edit_p.values())
    no_bash = isinstance(bash_p, dict) and not any(v in ("allow", "ask") for v in bash_p.values())
    return no_edit and no_bash


def validate_agent_dir(dir_path, label):
    count = 0
    for f in sorted(os.listdir(dir_path)):
        if not f.endswith(".md"):
            continue
        count += 1
        stem = f[:-3]
        p = os.path.join(dir_path, f)
        rel = f"{label}/{f}"
        try:
            fm, _ = parse_frontmatter(p)
        except Exception as exc:
            fail(f"{rel} malformed YAML frontmatter: {exc}")
            continue

        if fm.get("name") != stem:
            fail(f"{rel}: name '{fm.get('name')}' != '{stem}'")
        if not str(fm.get("description") or "").strip():
            fail(f"{rel}: missing/empty description")
        if fm.get("subagent") is not True:
            fail(f"{rel}: subagent must be true")
        expected_main = stem == "spec-pipeline"
        if fm.get("mainAgent") is not expected_main:
            fail(f"{rel}: mainAgent must be {str(expected_main).lower()}")
        if "model" in fm:
            fail(f"{rel}: pins model '{fm.get('model')}' (violates ADR 0011)")

        tools = fm.get("tools")
        readonly = agent_is_readonly(fm)
        if readonly:
            # Read-only agents either omit tools: (Antigravity read-only default + OpenCode compatible)
            # or explicitly declare [read_file], never write/command tools.
            if tools is not None and tools != ["read_file"]:
                fail(f"{rel}: read-only agent must omit tools or set [read_file], got {tools}")
        else:
            if not isinstance(tools, list) or not tools:
                fail(f"{rel}: write/command agent must declare a non-empty tools list")
            else:
                allowed = ALLOWED_TOOLS | (ORCHESTRATOR_TOOLS if expected_main else set())
                unknown = [t for t in tools if t not in allowed]
                if unknown:
                    fail(f"{rel}: unrecognized Antigravity tool(s): {unknown}")
                if expected_main and not ORCHESTRATOR_TOOLS.issubset(tools):
                    fail(f"{rel}: orchestrator must declare {sorted(ORCHESTRATOR_TOOLS)} to delegate stages")
    return count


# 3. Check .agents/agents (and optional agents-optional / .agents/agents.json)
dot_agents_dir = os.path.join(agents_dot, "agents")
if not os.path.isdir(dot_agents_dir):
    fail("missing .agents/agents directory (or dangling symlink)")
else:
    # In the standards repo itself, .agents/agents must be a symlink to ../agents.
    if os.path.isdir(os.path.join(root, "agents")) and not os.path.islink(dot_agents_dir):
        fail(".agents/agents must be a symlink to ../agents (no duplicated agent files)")
    checked = validate_agent_dir(dot_agents_dir, ".agents/agents")
    if checked == 0:
        fail(".agents/agents contains no agent .md files")

    opt_dir = os.path.join(root, "agents-optional")
    if os.path.isdir(opt_dir):
        checked += validate_agent_dir(opt_dir, "agents-optional")

    agents_json_path = os.path.join(agents_dot, "agents.json")
    if os.path.isfile(agents_json_path):
        try:
            with open(agents_json_path, "r", encoding="utf-8") as fh:
                adoc = json.load(fh)
            for item in adoc.get("entries") or []:
                rel = item.get("path", "")
                resolved = os.path.join(root, rel)
                if not rel or not os.path.isdir(resolved):
                    fail(f".agents/agents.json entry path does not exist: {rel}")
                else:
                    checked += validate_agent_dir(resolved, rel)
        except Exception as exc:
            fail(f".agents/agents.json invalid JSON: {exc}")

    if not any("agents" in v for v in violations):
        ok(f"all {checked} symlinked/registered agent definitions pass Antigravity schema, tool-scoping, and ADR-0011 checks")

# 4. Check .agents/skills/{spec,build,autopilot}/SKILL.md
required_skills = ("spec", "build", "autopilot")
for sk in required_skills:
    sk_path = os.path.join(agents_dot, "skills", sk, "SKILL.md")
    if not os.path.isfile(sk_path):
        fail(f"missing .agents/skills/{sk}/SKILL.md")
        continue
    try:
        fm, lines = parse_frontmatter(sk_path)
    except Exception as exc:
        fail(f".agents/skills/{sk}/SKILL.md malformed frontmatter: {exc}")
        continue
    if fm.get("name") != sk:
        fail(f".agents/skills/{sk}/SKILL.md: name '{fm.get('name')}' != '{sk}'")
    desc = str(fm.get("description") or "").strip()
    if not desc or len(desc) > 1024:
        fail(f".agents/skills/{sk}/SKILL.md: invalid description length ({len(desc)})")
    if len(lines) > 500:
        fail(f".agents/skills/{sk}/SKILL.md: exceeds 500 lines ({len(lines)})")

if not any(".agents/skills/" in v for v in violations):
    ok("all 3 pipeline skills (.agents/skills/{spec,build,autopilot}/SKILL.md) pass Agent Skills checks")

# 5. PreToolUse hook behavioral smoke check (invoked via hooks.json shell command from .agents/ cwd)
if hook_bin:
    hook_cmd = hdoc["engineering-standards-guard"]["PreToolUse"][0]["hooks"][0]["command"]
    probes = [
        ("run_command", {"CommandLine": "git push --force origin feat/x"}, "deny"),
        ("run_command", {"CommandLine": "rtk git push origin main"}, "deny"),
        ("run_command", {"CommandLine": "git tag v1.0.0"}, "deny"),
        ("run_command", {"CommandLine": "vercel deploy --prod"}, "deny"),
        ("write_file", {"Path": "/workspace/config/agent.local.env"}, "deny"),
        ("run_command", {"CommandLine": "rtk git commit -m 'feat: demo'"}, "ask"),
        ("edit_file", {"Path": "/workspace/scripts/check-code-principles.sh"}, "ask"),
        ("run_command", {"CommandLine": "rtk make validate"}, "allow"),
    ]
    hook_errors = 0
    for tname, targs, expected in probes:
        payload = json.dumps({"toolCall": {"id": "p1", "name": tname, "args": targs}, "cwd": root})
        res = subprocess.run(
            ["sh", "-c", hook_cmd],
            cwd=agents_dot,
            input=payload,
            text=True,
            capture_output=True,
        )
        if res.returncode != 0:
            fail(f"PreToolUse hook exited {res.returncode} on {tname} {targs}")
            hook_errors += 1
            continue
        try:
            parsed = json.loads(res.stdout)
        except Exception as exc:
            fail(f"PreToolUse hook emitted invalid JSON on {tname}: {exc}")
            hook_errors += 1
            continue
        extra_keys = set(parsed.keys()) - {"decision", "reason"}
        if extra_keys:
            fail(f"PreToolUse hook emitted non-protojson keys {extra_keys}")
            hook_errors += 1
        if parsed.get("decision") != expected:
            fail(f"PreToolUse hook on {tname} {targs}: expected '{expected}', got '{parsed.get('decision')}'")
            hook_errors += 1
    if hook_errors == 0:
        ok(f"PreToolUse hook command passed all {len(probes)} behavioral contract probes from .agents/ cwd")

sys.exit(1 if violations else 0)
PY
}

self_test() {
  local work failures=0
  work="$(mktemp -d)"
  trap 'rm -rf "$work"' RETURN

  # Build a clean hermetic standards fixture with .agents/agents -> ../agents symlink.
  mkdir -p "$work/std/scripts" "$work/std/skills" "$work/std/language-specific" "$work/std/.agents"
  cp -r "$DEFAULT_ROOT/agents" "$DEFAULT_ROOT/agents-optional" "$DEFAULT_ROOT/templates" "$work/std/"
  cp -r "$DEFAULT_ROOT/.agents/skills" "$DEFAULT_ROOT/.agents/skills.json" "$DEFAULT_ROOT/.agents/hooks.json" "$work/std/.agents/"
  ln -s ../agents "$work/std/.agents/agents"
  cp "$DEFAULT_ROOT/scripts/antigravity-pretool-guard.sh" "$DEFAULT_ROOT/scripts/check-antigravity.sh" "$work/std/scripts/"
  chmod +x "$work/std/scripts/"*.sh

  if run_gate "$work/std" >/dev/null 2>&1; then
    echo "SELF-TEST PASS: clean symlinked fixture passes"
  else
    echo "SELF-TEST FAIL: clean symlinked fixture failed unexpectedly"
    failures=$((failures + 1))
  fi

  # Case 1: replacing .agents/agents symlink with a copied directory in standards root is rejected.
  rm "$work/std/.agents/agents"
  cp -r "$work/std/agents" "$work/std/.agents/agents"
  if run_gate "$work/std" >/dev/null 2>&1; then
    echo "SELF-TEST FAIL: non-symlink .agents/agents copy was not rejected"
    failures=$((failures + 1))
  else
    echo "SELF-TEST PASS: non-symlink .agents/agents copy rejected"
  fi
  rm -rf "$work/std/.agents/agents"
  ln -s ../agents "$work/std/.agents/agents"

  # Case 2: model pin in agents/spec-builder.md must be rejected.
  sed -i 's/^subagent: true$/subagent: true\nmodel: pro/' "$work/std/agents/spec-builder.md"
  if run_gate "$work/std" >/dev/null 2>&1; then
    echo "SELF-TEST FAIL: model pin in agents/spec-builder.md was not rejected"
    failures=$((failures + 1))
  else
    echo "SELF-TEST PASS: model pin rejected (ADR 0011)"
  fi
  cp "$DEFAULT_ROOT/agents/spec-builder.md" "$work/std/agents/spec-builder.md"

  # Case 3: write tools on read-only pr-review must be rejected.
  sed -i 's/^mainAgent: false$/mainAgent: false\ntools: [read_file, edit_file]/' "$work/std/agents/pr-review.md"
  if run_gate "$work/std" >/dev/null 2>&1; then
    echo "SELF-TEST FAIL: write tool on read-only pr-review was not rejected"
    failures=$((failures + 1))
  else
    echo "SELF-TEST PASS: write tool on read-only agent rejected"
  fi
  cp "$DEFAULT_ROOT/agents/pr-review.md" "$work/std/agents/pr-review.md"

  # Case 3b: orchestrator without invoke_subagent must be rejected (it could not delegate).
  sed -i 's/, invoke_subagent\]/]/' "$work/std/agents/spec-pipeline.md"
  if run_gate "$work/std" >/dev/null 2>&1; then
    echo "SELF-TEST FAIL: spec-pipeline without invoke_subagent was not rejected"
    failures=$((failures + 1))
  else
    echo "SELF-TEST PASS: orchestrator without delegation tool rejected"
  fi
  cp "$DEFAULT_ROOT/agents/spec-pipeline.md" "$work/std/agents/spec-pipeline.md"

  # Case 3c: a stage agent holding invoke_subagent must be rejected (only the orchestrator delegates).
  sed -i 's/^tools: \[\(.*\)\]$/tools: [\1, invoke_subagent]/' "$work/std/agents/spec-builder.md"
  if run_gate "$work/std" >/dev/null 2>&1; then
    echo "SELF-TEST FAIL: invoke_subagent on stage agent was not rejected"
    failures=$((failures + 1))
  else
    echo "SELF-TEST PASS: delegation tool on stage agent rejected"
  fi
  cp "$DEFAULT_ROOT/agents/spec-builder.md" "$work/std/agents/spec-builder.md"

  # Case 4: symlinked child repo + .agents/agents.json for agents-optional passes cleanly.
  mkdir -p "$work/child/.agents"
  ln -s "$work/std" "$work/child/.standards"
  cp "$work/std/templates/antigravity-skills.json.bridge" "$work/child/.agents/skills.json"
  ln -s ../.standards/.agents/hooks.json "$work/child/.agents/hooks.json"
  ln -s ../.standards/agents "$work/child/.agents/agents"
  ln -s ../.standards/.agents/skills "$work/child/.agents/skills"
  printf '{"entries":[{"path":".standards/agents-optional"}]}\n' > "$work/child/.agents/agents.json"
  if run_gate "$work/child" >/dev/null 2>&1; then
    echo "SELF-TEST PASS: symlinked child repo with optional agents passes"
  else
    echo "SELF-TEST FAIL: symlinked child repo failed validation"
    failures=$((failures + 1))
  fi

  [ "$failures" -eq 0 ]
}

case "${1:-}" in
  --self-test)
    if self_test; then
      echo -e "${GREEN}PASS${NC} check-antigravity --self-test: all 7 cases verified."
      exit 0
    else
      echo -e "${RED}FAIL${NC} check-antigravity --self-test failed."
      exit 1
    fi
    ;;
  -h | --help)
    sed -n '2,23s/^# \{0,1\}//p' "$0"
    exit 0
    ;;
  *)
    ROOT_ARG="${1:-$DEFAULT_ROOT}"
    if [ ! -d "$ROOT_ARG" ]; then
      echo "ERROR: directory not found: $ROOT_ARG" >&2
      exit 2
    fi
    if run_gate "$ROOT_ARG"; then
      echo -e "${GREEN}✔ Antigravity adaptation check: all checks passed.${NC}"
      exit 0
    else
      echo -e "${RED}✘ Antigravity adaptation check: violations found.${NC}"
      exit 1
    fi
    ;;
esac

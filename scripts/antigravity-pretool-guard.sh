#!/usr/bin/env bash
# antigravity-pretool-guard.sh — Antigravity PreToolUse lifecycle hook enforcing
# repository T3 prohibitions, T2 confirmation gates, and credential/gate-config
# protections (ADR 0030, parity with opencode.json permission.bash).
#
# Contract (Antigravity hooks.json PreToolUse):
#   stdin:  camelCase protojson payload with toolCall.{name,args} and cwd
#   stdout: strict protojson {"decision": "allow"|"ask"|"deny", "reason": "..."}
#   exit:   always 0 (non-zero fails open in workspace hooks; explicit "deny" blocks)
set -euo pipefail

exec python3 -c '
import json
import os
import re
import shlex
import subprocess
import sys


def emit(decision, reason=""):
    out = {"decision": decision}
    if reason:
        out["reason"] = reason
    sys.stdout.write(json.dumps(out) + "\n")
    sys.exit(0)


try:
    raw = sys.stdin.read()
    payload = json.loads(raw) if raw.strip() else {}
except Exception:
    emit("allow")

tool_call = payload.get("toolCall") or {}
tool_name = str(tool_call.get("name") or "")
args = tool_call.get("args") or {}
cwd = str(payload.get("cwd") or "")

GATE_FILE_PATTERNS = [
    re.compile(r"(^|/)check-code-principles\.sh$"),
    re.compile(r"(^|/)scripts/open-spec-pr\.sh$"),
    re.compile(r"(^|/)scripts/run-spec-build\.sh$"),
    re.compile(r"(^|/)pmd[^/]*\.xml$"),
    re.compile(r"(^|/)[^/]*golangci[^/]*\.ya?ml$"),
    re.compile(r"(^|/)\.eslintrc[^/]*$"),
    re.compile(r"(^|/)eslint\.config\.[^/]+$"),
]

PROTECTED_ENV_RE = re.compile(r"(^|/)config/(agent|model)\.local\.env$")


def check_file_target(path_str):
    norm = path_str.replace("\\", "/")
    if re.search(r"(^|/)config/agent\.local\.env$", norm):
        return ("deny", "Direct agent writes to config/agent.local.env are forbidden to protect credentials (AGENTS.md).")
    for pat in GATE_FILE_PATTERNS:
        if pat.search(norm):
            return ("ask", "Gate configuration files are protected; confirm intentional gate/threshold maintenance.")
    return ("allow", "")


if tool_name in ("edit_file", "write_file"):
    target_path = str(args.get("Path") or args.get("TargetFile") or "")
    decision, reason = check_file_target(target_path)
    emit(decision, reason)

if tool_name != "run_command":
    emit("allow")

cmd_line = str(args.get("CommandLine") or "").strip()
if not cmd_line:
    emit("allow")


def split_segments(cmd):
    # Split compound shell commands on ;, &&, ||, |, and newlines outside quotes.
    parts = re.split(r"(?:&&|\|\||[;|\n])", cmd)
    return [p.strip() for p in parts if p.strip()]


def unwrap_tokens(segment):
    try:
        tokens = shlex.split(segment, posix=True)
    except ValueError:
        tokens = segment.split()
    # Strip leading env assignments (KEY=val) and benign wrappers (rtk, rtk proxy, env, command).
    i = 0
    while i < len(tokens):
        tok = tokens[i]
        if re.match(r"^[A-Za-z_][A-Za-z0-9_]*=.*", tok):
            i += 1
            continue
        if tok == "rtk":
            i += 1
            if i < len(tokens) and tokens[i] == "proxy":
                i += 1
            continue
        if tok in ("env", "command"):
            i += 1
            continue
        break
    return tokens[i:]


def extract_git_subcommand(tokens):
    # Handle global git flags like: git -C <dir> -c k=v push ...
    if not tokens or os.path.basename(tokens[0]) != "git":
        return None, []
    i = 1
    while i < len(tokens):
        t = tokens[i]
        if t in ("-C", "-c", "--git-dir", "--work-tree", "--namespace", "--config-env"):
            i += 2
            continue
        if t.startswith(("-C", "-c", "--git-dir=", "--work-tree=", "--namespace=")):
            i += 1
            continue
        if t.startswith("-"):
            i += 1
            continue
        return t, tokens[i + 1:]
    return None, []


def current_branch(work_dir):
    if not work_dir or not os.path.isdir(work_dir):
        return ""
    try:
        res = subprocess.run(
            ["git", "-C", work_dir, "symbolic-ref", "--short", "HEAD"],
            capture_output=True,
            text=True,
            timeout=1,
        )
        if res.returncode == 0:
            return res.stdout.strip()
    except Exception:
        pass
    return ""


needs_ask = None

for seg in split_segments(cmd_line):
    tokens = unwrap_tokens(seg)
    if not tokens:
        continue
    binary = os.path.basename(tokens[0])

    # 1. Direct Vercel CLI deployment prohibition (ADR 0008).
    if binary in ("vercel", "vc"):
        rest = tokens[1:]
        if (rest and rest[0] == "deploy") or "--prod" in rest:
            emit("deny", "Direct vercel deploy is forbidden (ADR 0008); Vercel Git integration owns deployments.")
    if binary == "npx" and len(tokens) >= 2 and tokens[1] in ("vercel", "vc"):
        rest = tokens[2:]
        if (rest and rest[0] == "deploy") or "--prod" in rest:
            emit("deny", "Direct vercel deploy is forbidden (ADR 0008); Vercel Git integration owns deployments.")

    # 2. Git guardrails (opencode.json permission.bash parity + T3 never-list).
    sub, rest = extract_git_subcommand(tokens)
    if not sub:
        continue

    if sub == "tag":
        emit("deny", "Git version tags are forbidden (AGENTS.md); Semantic Release CI creates tags after merge to main.")

    if sub == "branch":
        has_force_delete = (
            "-D" in rest
            or ("--delete" in rest and ("--force" in rest or "-f" in rest))
            or ("-d" in rest and ("--force" in rest or "-f" in rest))
        )
        if has_force_delete:
            emit("deny", "Force-deleting branches (git branch -D) is forbidden by repository policy.")

    if sub == "add":
        for arg in rest:
            norm_arg = arg.replace("\\", "/")
            if PROTECTED_ENV_RE.search(norm_arg) or norm_arg in (".envrc", "./.envrc"):
                emit("deny", f"Staging {arg} is forbidden; local env and credential files must never be committed.")

    if sub == "push":
        for arg in rest:
            if arg in ("--force", "-f", "--force-with-lease") or arg.startswith("--force-with-lease="):
                emit("deny", "Force-pushing is forbidden by T3 governance (AGENTS.md).")
            if arg in ("--delete", "-d"):
                emit("deny", "Deleting remote branches via git push is forbidden by repository policy.")
            if arg.startswith(":") and len(arg) > 1:
                emit("deny", "Deleting remote refs via :refspec push is forbidden by repository policy.")
            if arg.startswith("+"):
                emit("deny", "Force-pushing via +refspec is forbidden by T3 governance (AGENTS.md).")

        # Collect positional args (remote, refspecs...) ignoring option flags.
        positionals = []
        skip_next = False
        for arg in rest:
            if skip_next:
                skip_next = False
                continue
            if arg in ("--repo", "--receive-pack", "--exec", "-o", "--push-option"):
                skip_next = True
                continue
            if arg.startswith("-"):
                continue
            positionals.append(arg)

        # positionals[0] is typically remote; positionals[1:] are refspecs.
        refspecs = positionals[1:] if len(positionals) >= 2 else []
        for ref in refspecs:
            dst = ref.split(":", 1)[1] if ":" in ref else ref
            dst_short = re.sub(r"^refs/heads/", "", dst)
            if dst_short.startswith("main") or dst_short.startswith("master"):
                emit("deny", f"Pushing to {dst_short} is forbidden (AGENTS.md: all changes reach main via PR).")

        if len(positionals) <= 1:
            br = current_branch(cwd)
            if br in ("main", "master"):
                emit("deny", f"Bare git push on branch {br} is forbidden (AGENTS.md: direct push to main/master is forbidden).")

        needs_ask = "AGENTS.md requires explicit confirmation before git push (carve-out: scripts/open-spec-pr.sh on spec/NNN-slug)."

    if sub == "commit":
        if needs_ask is None:
            needs_ask = "AGENTS.md requires explicit confirmation before git commit (carve-out: scripts/open-spec-pr.sh on spec/NNN-slug)."

if needs_ask:
    emit("ask", needs_ask)

emit("allow")
'

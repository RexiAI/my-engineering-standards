#!/usr/bin/env bats
# ac-052-e2e-review-commands.bats — Acceptance tests for spec 052:
# /e2e and /review slash commands for OpenCode and Antigravity.

load test_helper

setup() {
  setup_tmpdir
}

teardown() {
  teardown_tmpdir
}

parse_yaml_frontmatter() { # parse_yaml_frontmatter FILE PYTHON_EXPR
  python3 - "$1" "$2" <<'PY'
import sys, yaml
path, expr = sys.argv[1], sys.argv[2]
with open(path, "r", encoding="utf-8") as fh:
    text = fh.read()
assert text.startswith("---\n"), f"{path}: missing opening ---"
end = text.find("\n---\n", 4)
assert end != -1, f"{path}: missing closing ---"
fm = yaml.safe_load(text[4:end]) or {}
assert isinstance(fm, dict), f"{path}: frontmatter must be a mapping"
assert eval(expr, {"fm": fm, "text": text, "lines": text.splitlines()}), f"check failed: {expr}"
PY
}

make_antigravity_fixture() { # make_antigravity_fixture DEST
  local dest="$1"
  mkdir -p "$dest/scripts" "$dest/skills" "$dest/language-specific" "$dest/.agents"
  cp -r "$REPO_ROOT/agents" "$REPO_ROOT/agents-optional" "$REPO_ROOT/templates" "$dest/"
  cp -r "$REPO_ROOT/.agents/skills" "$REPO_ROOT/.agents/skills.json" "$REPO_ROOT/.agents/hooks.json" "$dest/.agents/"
  ln -s ../agents "$dest/.agents/agents"
  cp "$REPO_ROOT/scripts/antigravity-pretool-guard.sh" "$REPO_ROOT/scripts/check-antigravity.sh" "$dest/scripts/"
  chmod +x "$dest/scripts/"*.sh
}

@test "AC-052-01: OpenCode /e2e command delegates \$ARGUMENTS to e2e-runner" {
  local f="$REPO_ROOT/commands/e2e.md"
  [ -f "$f" ]

  run parse_yaml_frontmatter "$f" 'bool(str(fm.get("description") or "").strip()) and len(lines) <= 40'
  assert_exit_code 0 "$status"

  grep -qF '$ARGUMENTS' "$f"
  grep -qF '`e2e-runner` subagent' "$f"
  grep -qiE 'author|maintain' "$f"
  grep -qi 'bug-bash' "$f"
  ! grep -qiE 'run `git commit`|run `git push`|commit and push' "$f"
}

@test "AC-052-02: OpenCode /review command delegates diff review to pr-review read-only" {
  local f="$REPO_ROOT/commands/review.md"
  [ -f "$f" ]

  run parse_yaml_frontmatter "$f" 'bool(str(fm.get("description") or "").strip()) and len(lines) <= 40'
  assert_exit_code 0 "$status"

  grep -qF '$ARGUMENTS' "$f"
  grep -qF '`pr-review` subagent' "$f"
  grep -qi 'PR' "$f"
  grep -qiE 'branch|commit range' "$f"
  grep -qiE 'local diff|working tree' "$f"
  grep -qi 'inline' "$f"
  grep -qi 'read-only' "$f"
  grep -qiE 'suggested fixes|concrete' "$f"
}

@test "AC-052-03: scripts/check-orchestration.sh validates /e2e and /review OpenCode commands" {
  [ -f "$REPO_ROOT/commands/e2e.md" ]
  [ -f "$REPO_ROOT/commands/review.md" ]

  run bash "$REPO_ROOT/scripts/check-orchestration.sh" "$REPO_ROOT"
  assert_exit_code 0 "$status"
  [[ "$output" != *"[BROKEN]"* ]]
}

@test "AC-052-04: Antigravity /e2e skill delegates to e2e-runner via invoke_subagent" {
  local f="$REPO_ROOT/.agents/skills/e2e/SKILL.md"
  [ -f "$f" ]

  run parse_yaml_frontmatter "$f" 'fm.get("name") == "e2e" and 1 <= len(str(fm.get("description") or "").strip()) <= 1024 and fm.get("license") == "See repo root" and len(lines) <= 80'
  assert_exit_code 0 "$status"

  grep -qF 'invoke_subagent' "$f"
  grep -qF 'e2e-runner' "$f"
  grep -qiE 'author|maintain' "$f"
  grep -qi 'bug-bash' "$f"
  grep -qF 'tests/**' "$f"
  grep -qF 'e2e.config.ts' "$f"
  grep -qi 'artifact' "$f"
  grep -qiE 'no commit|never commit' "$f"
}

@test "AC-052-05: Antigravity /review skill delegates to pr-review via invoke_subagent read-only" {
  local f="$REPO_ROOT/.agents/skills/review/SKILL.md"
  [ -f "$f" ]

  run parse_yaml_frontmatter "$f" 'fm.get("name") == "review" and 1 <= len(str(fm.get("description") or "").strip()) <= 1024 and fm.get("license") == "See repo root" and len(lines) <= 80'
  assert_exit_code 0 "$status"

  grep -qF 'invoke_subagent' "$f"
  grep -qF 'pr-review' "$f"
  grep -qi 'PR' "$f"
  grep -qiE 'branch|commit range' "$f"
  grep -qiE 'local diff|working tree' "$f"
  grep -qi 'read-only' "$f"
  grep -qiE 'suggested fixes|concrete' "$f"
}

@test "AC-052-06: e2e-runner and pr-review remain restricted subagents" {
  local e2e="$REPO_ROOT/agents/e2e-runner.md"
  local rev="$REPO_ROOT/agents/pr-review.md"

  run parse_yaml_frontmatter "$e2e" 'fm.get("subagent") is True and fm.get("mainAgent") is False and fm["permission"]["edit"].get("tests/**") == "allow" and fm["permission"]["edit"].get("e2e.config.ts") == "allow" and fm["permission"]["edit"].get("*") == "deny" and fm["permission"]["bash"].get("git commit*") == "deny" and fm["permission"]["bash"].get("git push*") == "deny"'
  assert_exit_code 0 "$status"

  run parse_yaml_frontmatter "$rev" 'fm.get("subagent") is True and fm.get("mainAgent") is False and "tools" not in fm and fm["permission"]["edit"].get("*") == "deny" and fm["permission"]["bash"].get("*") == "deny"'
  assert_exit_code 0 "$status"
}

@test "AC-052-07: scripts/check-antigravity.sh validates all 5 slash-command skills" {
  run bash "$REPO_ROOT/scripts/check-antigravity.sh" "$REPO_ROOT"
  assert_exit_code 0 "$status"
  [[ "$output" == *"all 5"* ]]
  [[ "$output" == *"e2e"* ]]
  [[ "$output" == *"review"* ]]

  run bash "$REPO_ROOT/scripts/check-antigravity.sh" --self-test
  assert_exit_code 0 "$status"
}

@test "AC-052-08: scripts/check-antigravity.sh fails closed on missing or invalid /e2e or /review skill" {
  local fx="$TMPDIR_HELPER/std"
  make_antigravity_fixture "$fx"

  # Missing e2e skill
  rm -rf "$fx/.agents/skills/e2e"
  run bash "$fx/scripts/check-antigravity.sh" "$fx"
  assert_exit_code 1 "$status"
  [[ "$output" == *"FAIL:"*"e2e"* ]]

  # Restore e2e, remove review skill
  cp -r "$REPO_ROOT/.agents/skills/e2e" "$fx/.agents/skills/e2e"
  rm -rf "$fx/.agents/skills/review"
  run bash "$fx/scripts/check-antigravity.sh" "$fx"
  assert_exit_code 1 "$status"
  [[ "$output" == *"FAIL:"*"review"* ]]

  # Restore review, corrupt name field in e2e
  cp -r "$REPO_ROOT/.agents/skills/review" "$fx/.agents/skills/review"
  sed -i 's/^name: e2e$/name: wrong-name/' "$fx/.agents/skills/e2e/SKILL.md"
  run bash "$fx/scripts/check-antigravity.sh" "$fx"
  assert_exit_code 1 "$status"
  [[ "$output" == *"FAIL:"*"e2e"* ]]

  # Restore e2e, corrupt name field in review
  cp "$REPO_ROOT/.agents/skills/e2e/SKILL.md" "$fx/.agents/skills/e2e/SKILL.md"
  sed -i 's/^name: review$/name: wrong-review/' "$fx/.agents/skills/review/SKILL.md"
  run bash "$fx/scripts/check-antigravity.sh" "$fx"
  assert_exit_code 1 "$status"
  [[ "$output" == *"FAIL:"*"review"* ]]
}

@test "AC-052-09: docs/ANTIGRAVITY.md documents /e2e and /review slash commands" {
  local doc="$REPO_ROOT/docs/ANTIGRAVITY.md"
  grep -qF '/e2e' "$doc"
  grep -qF '.agents/skills/e2e/SKILL.md' "$doc"
  grep -qF 'e2e-runner' "$doc"
  grep -qF '/review' "$doc"
  grep -qF '.agents/skills/review/SKILL.md' "$doc"
  grep -qF 'pr-review' "$doc"
  grep -qF 'subagent: true' "$doc"
  grep -qF 'mainAgent: false' "$doc"
}

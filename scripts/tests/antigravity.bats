#!/usr/bin/env bats
# antigravity.bats — unit and integration tests for the pure-symlink Antigravity
# adaptation (ADR 0030): .agents/agents -> ../agents, check-antigravity.sh,
# antigravity-pretool-guard.sh, and bootstrap.sh --with-antigravity.

load test_helper

CHILD=""

setup() {
  setup_tmpdir
  CHILD="$TMPDIR_HELPER/child"
  make_child_repo "$CHILD"
  export CHILD
}

teardown() {
  teardown_tmpdir
}

make_child_repo() { # make_child_repo DIR
  local child="$1" d f
  mkdir -p "$child/.standards/scripts"
  git -C "$child" init -q
  git -C "$child" config user.email "test@example.com"
  git -C "$child" config user.name "Test"
  git -C "$child" config commit.gpgsign false
  for d in templates language-specific agents agents-optional commands skills ci okf .github .agents; do
    ln -s "$REPO_ROOT/$d" "$child/.standards/$d"
  done
  for f in "$REPO_ROOT"/scripts/*; do
    ln -s "$f" "$child/.standards/scripts/$(basename "$f")"
  done
  rm -f "$child/.standards/scripts/bootstrap.sh" \
        "$child/.standards/scripts/capabilities.tsv"
  cp "$REPO_ROOT/scripts/bootstrap.sh" "$child/.standards/scripts/bootstrap.sh"
  cp "$REPO_ROOT/scripts/capabilities.tsv" "$child/.standards/scripts/capabilities.tsv"
}

run_bootstrap() {
  run bash -c 'cd "$1"; shift; exec bash ./.standards/scripts/bootstrap.sh "$@"' _ "$CHILD" "$@"
}

@test "antigravity: repo .agents/agents is a symlink to ../agents and passes check-antigravity.sh" {
  [ -L "$REPO_ROOT/.agents/agents" ]
  [ ! -e "$REPO_ROOT/scripts/sync-antigravity.sh" ]
  run bash "$REPO_ROOT/scripts/check-antigravity.sh" "$REPO_ROOT"
  assert_exit_code 0 "$status"
  [[ "$output" == *"Antigravity adaptation check: all checks passed"* ]]
}

@test "antigravity: check-antigravity.sh --self-test rejects copies, pins, and tool leaks" {
  run bash "$REPO_ROOT/scripts/check-antigravity.sh" --self-test
  assert_exit_code 0 "$status"
  [[ "$output" == *"check-antigravity --self-test: all 5 cases verified"* ]]
}

@test "antigravity: bootstrap.sh --with-antigravity symlinks child .agents and is idempotent" {
  run_bootstrap --with-antigravity
  assert_exit_code 0 "$status"
  [[ "$output" == *"CREATED agent-antigravity:"* ]]
  [ -f "$CHILD/.agents/skills.json" ]
  [ -L "$CHILD/.agents/hooks.json" ]
  [ -L "$CHILD/.agents/agents" ]
  [ -L "$CHILD/.agents/skills" ]
  [ -f "$CHILD/.agents/agents/spec-builder.md" ]
  [ -f "$CHILD/.agents/skills/spec/SKILL.md" ]
  [ ! -e "$CHILD/.agents/agents.json" ]

  run bash "$REPO_ROOT/scripts/check-antigravity.sh" "$CHILD"
  assert_exit_code 0 "$status"

  # Re-run is a no-op and reports SKIPPED (exists).
  run_bootstrap --with-antigravity
  assert_exit_code 0 "$status"
  [[ "$output" == *"SKIPPED (exists) agent-antigravity:"* ]]
}

@test "antigravity: bootstrap.sh --with-antigravity --copy-agents creates real copies" {
  local root="$TMPDIR_HELPER/child-copy"
  make_child_repo "$root"
  rm "$root/.standards/agents" "$root/.standards/.agents"
  cp -r "$REPO_ROOT/agents" "$root/.standards/agents"
  cp -r "$REPO_ROOT/.agents" "$root/.standards/.agents"

  run bash -c 'cd "$1"; exec bash ./.standards/scripts/bootstrap.sh --with-antigravity --copy-agents' _ "$root"
  assert_exit_code 0 "$status"
  [ -d "$root/.agents/agents" ]
  [ ! -L "$root/.agents/agents" ]
  [ -d "$root/.agents/skills" ]
  [ ! -L "$root/.agents/skills" ]
  [ -f "$root/.agents/hooks.json" ]
  [ ! -L "$root/.agents/hooks.json" ]

  run bash "$REPO_ROOT/scripts/check-antigravity.sh" "$root"
  assert_exit_code 0 "$status"
}

@test "antigravity: bootstrap.sh --with-antigravity --with-media wires .agents/agents.json without copying" {
  command -v node >/dev/null 2>&1 || skip "node not installed"
  run_bootstrap --with-antigravity --with-media
  assert_exit_code 0 "$status"
  [ -f "$CHILD/.agents/agents.json" ]
  grep -qF '.standards/agents-optional' "$CHILD/.agents/agents.json"

  run bash "$REPO_ROOT/scripts/check-antigravity.sh" "$CHILD"
  assert_exit_code 0 "$status"
}

@test "antigravity: PreToolUse hook blocks bare git push on main and allows feature push with ask" {
  git -C "$CHILD" checkout -q -b main
  git -C "$CHILD" commit --allow-empty -q -m "chore: init"

  local payload
  payload=$(printf '{"toolCall":{"id":"1","name":"run_command","args":{"CommandLine":"rtk git push"}},"cwd":"%s"}' "$CHILD")
  run bash -c 'printf "%s" "$1" | "$2"' _ "$payload" "$REPO_ROOT/scripts/antigravity-pretool-guard.sh"
  assert_exit_code 0 "$status"
  [[ "$output" == *'"decision": "deny"'* ]]

  git -C "$CHILD" checkout -q -b feature/demo
  run bash -c 'printf "%s" "$1" | "$2"' _ "$payload" "$REPO_ROOT/scripts/antigravity-pretool-guard.sh"
  assert_exit_code 0 "$status"
  [[ "$output" == *'"decision": "ask"'* ]]
}

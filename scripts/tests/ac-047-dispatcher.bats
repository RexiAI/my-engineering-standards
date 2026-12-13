#!/usr/bin/env bats
# ac-047-dispatcher.bats — acceptance tests for spec 047 Task 6
# (specs/047-retire-extra-pipeline-agents/20-acceptance/AC-047-dispatcher.md).
# The dispatcher sequences; the skill only triggers it; archiving is scripted,
# embeds the evidence artifacts, and refuses without deploy evidence.

load test_helper
bats_require_minimum_version 1.5.0

CMD="$REPO_ROOT/commands/build.md"
SKILL="$REPO_ROOT/.agents/skills/build/SKILL.md"
ARCHIVE="$REPO_ROOT/scripts/archive-spec.sh"
RETIRED='spec-coder|spec-refactorer|spec-mutation-runner|spec-deployer|spec-ux'

setup() { setup_tmpdir; }
teardown() { teardown_tmpdir; }

# seed_spec <repo> <slug> — a minimal finished spec (30-report + 40-deploy),
# committed so archive-spec.sh's git rm can run.
seed_spec() {
  local repo="$1" slug="${2:-903-dispatch}"
  local spec="$repo/specs/$slug"
  mkdir -p "$spec/20-acceptance" "$repo/docs/changes"
  printf '# tasks\n\ntask list\n' > "$spec/10-tasks.md"
  printf '## AC-903-01: scenario one\n\nGiven/When/Then\n' > "$spec/20-acceptance/AC-903-01.md"
  printf '# verification\n\nverdict\n' > "$spec/25-verification.md"
  printf '# report\n\ngates green\n' > "$spec/30-report.md"
  printf 'Verdict: PASS\nDeploy URL: https://903.example\n' > "$spec/40-deploy.md"
  git -C "$repo" init -q
  git -C "$repo" config user.email "test@example.com"
  git -C "$repo" config user.name "Test"
  git -C "$repo" add -A
  git -C "$repo" commit -qm "seed $slug"
}

@test "AC-047-24 — the build sequence names at most two build agents" {
  [ -f "$CMD" ]
  grep -qF 'spec-builder' "$CMD"
  grep -qF 'spec-verifier' "$CMD"
  grep -qE 'optional `spec-verifier`|split mode only' "$CMD"
  grep -qF 'stage 5b' "$CMD"
  grep -qF 'stage 5d' "$CMD"
  grep -qF 'spec-pr-opener' "$CMD"
  grep -qF 'scripts/detect-risk-profile.sh --diff' "$CMD"
  ! grep -qE "$RETIRED" "$CMD"
  # stage 5b appears before stage 5d, and risk detection before 5b
  [ "$(grep -n 'detect-risk-profile.sh --diff' "$CMD" | head -1 | cut -d: -f1)" -lt \
    "$(grep -n 'for stage 5b only' "$CMD" | head -1 | cut -d: -f1)" ]
  # implementing agents in split mode: builder + verifier only (PR Opener is tail)
  local implementing
  implementing="$(grep -oE '`spec-(builder|verifier)`' "$CMD" | sort -u | wc -l | tr -d ' ')"
  [ "$implementing" -eq 2 ]
}

@test "AC-047-25 — the command body carries no inline gate procedure" {
  [ "$(wc -l < "$CMD" | tr -d ' ')" -le 70 ]
  ! grep -qE 'bash scripts/check-|\./scripts/check-' "$CMD"
  local s
  for s in scripts/resolve-pipeline-mode.sh scripts/verify-production-deploy.sh \
           scripts/archive-spec.sh scripts/check-audit-trail.sh; do
    grep -qF "$s" "$CMD" || { echo "missing mechanical step: $s" >&2; return 1; }
  done
  grep -qF 'Exit 2 is a usage or' "$CMD"
  grep -qF 'invalid-profile error' "$CMD"
  grep -qF 'never a mode decision' "$CMD"
  run bash "$REPO_ROOT/scripts/check-orchestration.sh"
  [ "$status" -eq 0 ]
}

@test "AC-047-26 — the command is the one build procedure and the skill only points at it" {
  grep -qF 'commands/build.md' "$SKILL"
  grep -qiE 'trigger|when to use' "$SKILL"
  # no stage list or step procedure of its own
  ! grep -qEi 'stage [0-9]' "$SKILL"
  ! grep -qE '^[[:space:]]*[0-9]+\. ' "$SKILL"
  ! grep -qE "$RETIRED" "$SKILL"
  # every script and agent name in the skill is owned by the command
  local name
  while IFS= read -r name; do
    [ -n "$name" ] || continue
    grep -qF "$name" "$CMD" || { echo "skill names an unowned script: $name" >&2; return 1; }
  done < <(grep -oE 'scripts/[A-Za-z0-9._-]+\.(sh|ps1)' "$SKILL" | sort -u)
  while IFS= read -r name; do
    [ -n "$name" ] || continue
    grep -qF "$name" "$CMD" || { echo "skill names an unowned agent: $name" >&2; return 1; }
  done < <(grep -oE 'spec-[a-z-]+' "$SKILL" | sort -u | grep -v '^spec-pipeline$')
}

@test "AC-047-27 — archiving is scripted, embeds the evidence, and runs before the push" {
  grep -qF 'scripts/archive-spec.sh $ARGUMENTS' "$CMD"
  grep -qF 'stage 5d' "$CMD"
  grep -qF 'before committing and pushing' "$CMD"
  ! ls "$REPO_ROOT/agents" | grep -qi 'archive'
  grep -qF 'archive-spec.sh' "$REPO_ROOT/docs/SPEC_PIPELINE.md"

  local repo="$TMPDIR_HELPER/repo"
  seed_spec "$repo" 903-dispatch
  local spec="$repo/specs/903-dispatch"
  printf '# audit\n\n## Incomplete\n\nnone\n' > "$spec/32-final-audit.md"
  printf 'Kind: tool\n\nTask: build\n' > "$spec/35-harness-issues.md"
  git -C "$repo" add -A && git -C "$repo" commit -qm "evidence"
  run bash -c "cd '$repo' && bash '$ARCHIVE' 903-dispatch"
  [ "$status" -eq 0 ]
  local archive="$repo/docs/changes/903-dispatch.md"
  grep -qxF '## 32-final-audit.md' "$archive"
  grep -qxF '## 35-harness-issues.md' "$archive"

  # a folder without the two optional artifacts still archives
  local repo2="$TMPDIR_HELPER/repo2"
  seed_spec "$repo2" 904-plain
  run bash -c "cd '$repo2' && bash '$ARCHIVE' 904-plain"
  [ "$status" -eq 0 ]
  [ -f "$repo2/docs/changes/904-plain.md" ]
  ! grep -qxF '## 32-final-audit.md' "$repo2/docs/changes/904-plain.md"
}

@test "AC-047-28 — the archive script requires deploy evidence and names no deleted agent" {
  local repo="$TMPDIR_HELPER/repo"
  seed_spec "$repo" 905-deploy
  local spec="$repo/specs/905-deploy"

  rm "$spec/40-deploy.md"
  git -C "$repo" add -A && git -C "$repo" commit -qm "no deploy"
  run bash -c "cd '$repo' && bash '$ARCHIVE' 905-deploy"
  [ "$status" -eq 1 ]
  [ -d "$spec" ]
  [[ "$output" == *"30-report.md"* ]]
  [[ "$output" == *"## Mutation testing"* ]]
  [[ "$output" == *"scripts/run-mutation.sh"* ]]

  printf 'Verdict: FAIL\n' > "$spec/40-deploy.md"
  git -C "$repo" add -A && git -C "$repo" commit -qm "fail deploy"
  run bash -c "cd '$repo' && bash '$ARCHIVE' 905-deploy"
  [ "$status" -eq 1 ]
  [ -d "$spec" ]

  printf 'Verdict: SKIP\nReason: non-frontend lane\n' > "$spec/40-deploy.md"
  git -C "$repo" add -A && git -C "$repo" commit -qm "skip deploy"
  run bash -c "cd '$repo' && bash '$ARCHIVE' 905-deploy"
  [ "$status" -eq 0 ]
  [ -f "$repo/docs/changes/905-deploy.md" ]

  ! grep -qE "$RETIRED" "$ARCHIVE"
}

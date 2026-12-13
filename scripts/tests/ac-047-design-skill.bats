#!/usr/bin/env bats
# ac-047-design-skill.bats — acceptance tests for spec 047 Task 5
# (specs/047-retire-extra-pipeline-agents/20-acceptance/AC-047-design-skill.md).
# UX folds into a conditional skill loaded by the specifier; no Stage 1.5 agent.

load test_helper
bats_require_minimum_version 1.5.0

SKILL="$REPO_ROOT/skills/design-read/SKILL.md"
REF="$REPO_ROOT/skills/design-read/references/ux.md"
SPECIFIER="$REPO_ROOT/agents/spec-specifier.md"
POINTER="$REPO_ROOT/docs/spec-pipeline/ux.md"
HARNESS="$REPO_ROOT/docs/spec-pipeline/harness-modes.md"

setup() { setup_tmpdir; }
teardown() { teardown_tmpdir; }

frontmatter() { awk 'NR==1 && $0=="---"{f=1;next} f && $0=="---"{exit} f' "$1"; }

@test "AC-047-20 — the design skill is a valid skill" {
  [ -f "$SKILL" ]
  local fm
  fm="$(frontmatter "$SKILL")"
  printf '%s\n' "$fm" | grep -qx 'name: design-read'
  local desc
  desc="$(printf '%s\n' "$fm" | sed -nE 's/^description:[[:space:]]*(.*)$/\1/p')"
  [ -n "$desc" ]
  [[ "$desc" == *"15-design.md"* ]]
  [[ "$desc" == *"Load conditionally"* ]]
  [ "$(wc -l < "$SKILL" | tr -d ' ')" -lt 500 ]
  grep -qx '# Validation' "$SKILL"
  grep -qx '# Margin notes' "$SKILL"
  run bash "$REPO_ROOT/scripts/check-skills.sh"
  assert_exit_code 0 "$status"
}

@test "AC-047-21 — the skill carries the design read and the artifact contract" {
  grep -qi 'names a \*\*UI surface\*\*' "$SKILL"
  grep -qx '# The design read' "$SKILL"
  grep -qF 'DESIGN_VARIANCE' "$SKILL"
  grep -qF 'MOTION_INTENSITY' "$SKILL"
  grep -qF 'VISUAL_DENSITY' "$SKILL"
  grep -qF '# Per-task directives' "$SKILL"
  grep -qF '15-design.md output contract' "$SKILL"
  grep -qF 'specs/NNN-slug/15-design.md' "$SKILL"
  # detail lives one level deep, and the docs file is a pointer
  [ -f "$REF" ]
  grep -qF 'references/ux.md' "$SKILL"
  grep -qF 'skills/design-read/SKILL.md' "$POINTER"
  ! grep -qF '## Design workflow' "$POINTER"
  ! grep -qF '15-design.md template' "$POINTER"
}

@test "AC-047-22 — the specifier loads it conditionally and skips cleanly" {
  grep -qF '`skills/design-read/SKILL.md`' "$SPECIFIER"
  grep -qF 'write `specs/NNN-slug/15-design.md`' "$SPECIFIER"
  grep -qF 'write no design artifact' "$SPECIFIER"
  grep -qF 'Design: skipped (no UI surface)' "$SPECIFIER"
}

@test "AC-047-23 — no Stage 1.5 agent remains and the escape hatch is documented" {
  local f
  for f in "$REPO_ROOT/docs/SPEC_PIPELINE.md" "$REPO_ROOT/commands/spec.md" \
           "$REPO_ROOT/.agents/skills/spec/SKILL.md"; do
    ! grep -qi 'stage 1\.5' "$f" || { echo "$f names Stage 1.5" >&2; return 1; }
    ! grep -q 'spec-ux' "$f" || { echo "$f names spec-ux" >&2; return 1; }
  done
  grep -qi 'design task may have its own agent only when design' "$HARNESS"
  grep -qi 'added by a later spec' "$HARNESS"
  [ ! -e "$REPO_ROOT/agents/spec-ux.md" ]
}

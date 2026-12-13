#!/usr/bin/env bats
# ac-047-docs-surfaces.bats — acceptance tests for spec 047 Task 9
# (specs/047-retire-extra-pipeline-agents/20-acceptance/AC-047-docs-surfaces.md).
# The docs and both harness surfaces describe the four-agent cast, one owner for
# the profile rules, and unchanged gate thresholds.

load test_helper
bats_require_minimum_version 1.5.0

INDEX="$REPO_ROOT/docs/SPEC_PIPELINE.md"
HARNESS="$REPO_ROOT/docs/spec-pipeline/harness-modes.md"
LITE="$REPO_ROOT/docs/spec-pipeline/lite-mode.md"
AUDIT="$REPO_ROOT/docs/spec-pipeline/audit-contract.md"
GOV="$REPO_ROOT/docs/GOVERNANCE.md"
AGY="$REPO_ROOT/docs/ANTIGRAVITY.md"
AGENTS_MD="$REPO_ROOT/AGENTS.md"
README="$REPO_ROOT/README.md"
RETIRED='spec-coder|spec-refactorer|spec-mutation-runner|spec-deployer|spec-ux'

setup() { setup_tmpdir; }
teardown() { teardown_tmpdir; }

section() { # section <file> <heading> — body of a `## <heading>` section
  awk -v h="## $2" '$0==h{f=1;next} /^## /{if(f)exit} f' "$1"
}

@test "AC-047-37 — stages, stage files, artifacts, and lite mode describe the surviving pipeline" {
  local stages
  stages="$(section "$INDEX" Stages)"
  local a
  for a in spec-specifier spec-builder spec-verifier spec-pr-opener; do
    printf '%s\n' "$stages" | grep -qF "$a" || { echo "stage table missing $a" >&2; return 1; }
  done
  printf '%s\n' "$stages" | grep -qi 'split profile only'
  printf '%s\n' "$stages" | grep -qi 'human gate'
  ! printf '%s\n' "$stages" | grep -qE "$RETIRED"

  # every stage-file reference resolves
  local ref
  while IFS= read -r ref; do
    [ -n "$ref" ] || continue
    [ -f "$REPO_ROOT/$ref" ] || { echo "stage file missing: $ref" >&2; return 1; }
  done < <(section "$INDEX" 'Stage files' | grep -oE 'docs/spec-pipeline/[a-z-]+\.md' | sort -u)

  local layout
  layout="$(section "$INDEX" 'Artifact layout')"
  printf '%s\n' "$layout" | grep -qF '32-final-audit.md'
  printf '%s\n' "$layout" | grep -qF '35-harness-issues.md'
  printf '%s\n' "$layout" | grep -qF '40-deploy.md'

  local lite
  lite="$(section "$INDEX" 'Lite mode')"
  printf '%s\n' "$lite" | grep -qF 'docs/spec-pipeline/harness-modes.md'
  printf '%s\n' "$lite" | grep -qF 'scripts/resolve-pipeline-mode.sh'
  ! printf '%s\n' "$lite" | grep -qE 'frontier|standard|small|unknown'
  ! printf '%s\n' "$lite" | grep -qF 'lite-trigger.sh'
  ! printf '%s\n' "$lite" | grep -qF 'classify-spec-size.sh'
}

@test "AC-047-38 — one document owns the profile rules and the legacy aliases" {
  grep -qF 'frontier (3) > standard (2) > small (1) > unknown (0)' "$HARNESS"
  grep -qi 'first match wins' "$HARNESS"
  grep -qi 'Split is permitted only when' "$HARNESS"
  grep -qi 'never adds agents' "$HARNESS"
  grep -qF '`frontier`' "$HARNESS"
  grep -qi 'single` on every conformance tier' "$HARNESS"
  grep -qF '| `0` |' "$HARNESS"
  grep -qF '| `2` |' "$HARNESS"
  grep -qF '`lite` and `full`' "$HARNESS"

  grep -qF '`lite` → `split`' "$LITE"
  grep -qF '`full` → `split`' "$LITE"
  grep -qi 'Neither token adds an agent' "$LITE"
  grep -qi 'ADR 0020' "$LITE"
  grep -qi 'capability-based' "$LITE"
  grep -qF 'scripts/resolve-pipeline-mode.sh' "$LITE"
  ! grep -qF 'lite-trigger.sh' "$LITE"
  ! grep -qF 'classify-spec-size.sh' "$LITE"

  # no other doc restates the class-to-profile table
  ! grep -qE 'frontier \(3\) > standard|class-to-profile' "$INDEX" "$GOV" "$AGY" "$README"
}

@test "AC-047-39 — governance, the Antigravity doc, AGENTS.md, and the readme match the files" {
  local table
  table="$(awk '/^### Agent-to-tier mapping/{f=1;next} f && /^No agent is mapped to T3/{exit} f' "$GOV")"
  printf '%s\n' "$table" | grep -F '| `spec-pr-opener` |' | grep -q 'T2'
  [ "$(printf '%s\n' "$table" | grep -cE '^\| `spec-[a-z-]+` \|')" -eq 5 ]
  ! printf '%s\n' "$table" | grep -qE "$RETIRED"
  grep -qF 'No-docs-mirror rule' "$GOV"

  # every agent with tools: is named as write-capable; no retired name
  local f name
  for f in "$REPO_ROOT"/agents/*.md; do
    grep -q '^tools:' "$f" || continue
    name="$(basename "$f" .md)"
    grep -qF "$name" "$AGY" || { echo "ANTIGRAVITY omits $name" >&2; return 1; }
  done
  ! grep -qE "$RETIRED" "$AGY"
  local agy_build
  agy_build="$(sed -n '/`\/build <NNN-slug>/,/`\/autopilot/p' "$AGY")"
  printf '%s\n' "$agy_build" | grep -qF 'scripts/resolve-pipeline-mode.sh'

  ! grep -qE "$RETIRED" "$AGENTS_MD"
  ! grep -qF 'Mutation Runner report' "$AGENTS_MD"
  grep -qF '30-report.md' "$AGENTS_MD"
  grep -qF 'scripts/run-mutation.sh' "$AGENTS_MD"

  local tree
  tree="$(sed -n '/^├── agents\//,/^├── skills\//p' "$README")"
  printf '%s\n' "$tree" | grep -qF 'spec-pipeline.md'
  for a in spec-specifier spec-builder spec-verifier spec-pr-opener; do
    printf '%s\n' "$tree" | grep -qF "$a.md" || { echo "README omits $a" >&2; return 1; }
  done
  ! printf '%s\n' "$tree" | grep -qE "$RETIRED"
}

@test "AC-047-40 — command surfaces agree, the build procedure has one owner, and no vendor id" {
  local spec_cmd spec_skill
  spec_cmd="$REPO_ROOT/commands/spec.md"
  spec_skill="$REPO_ROOT/.agents/skills/spec/SKILL.md"
  grep -qF 'skills/design-read/SKILL.md' "$spec_cmd"
  grep -qF 'skills/design-read/SKILL.md' "$spec_skill"
  grep -qF 'Design: skipped (no UI surface)' "$spec_cmd"
  ! grep -qi 'stage 1\.5' "$spec_cmd" "$spec_skill"
  ! grep -q 'spec-ux' "$spec_cmd" "$spec_skill"

  grep -qF 'canonical build' "$REPO_ROOT/.agents/skills/build/SKILL.md"
  grep -qF 'commands/build.md' "$REPO_ROOT/.agents/skills/build/SKILL.md"

  grep -qF 'scripts/record-harness-issue.sh' "$REPO_ROOT/commands/autopilot.md"
  grep -qF 'scripts/record-harness-issue.sh' "$REPO_ROOT/.agents/skills/autopilot/SKILL.md"

  grep -qF '| Builder |' "$AUDIT"
  grep -qF 'spec-builder' "$AUDIT"
  grep -qF '32-final-audit.md' "$AUDIT"
  grep -qF 'scripts/run-mutation.sh' "$AUDIT"
  grep -qF 'spec-pr-opener' "$AUDIT"
  ! grep -qE "$RETIRED" "$AUDIT"

  local f vendor_re
  vendor_re="deep""seek|anthro""pic|open""ai/|gpt""-|clau""de-|gem""ini"
  for f in "$INDEX" "$HARNESS" "$LITE" "$AUDIT" "$GOV" "$AGY" "$AGENTS_MD" "$README" \
           "$REPO_ROOT"/commands/*.md "$REPO_ROOT"/.agents/skills/*/SKILL.md; do
    ! grep -qEi "$vendor_re" "$f" || {
      echo "$f contains a vendor id" >&2
      return 1
    }
  done
  run bash "$REPO_ROOT/scripts/check-model-env.sh"
  [ "$status" -eq 0 ]
  run bash "$REPO_ROOT/scripts/check-agent-models.sh"
  [ "$status" -eq 0 ]
}

@test "AC-047-41 — gates and governance constraints are unchanged" {
  run bash "$REPO_ROOT/scripts/check-gate-consistency.sh"
  [ "$status" -eq 0 ]
  grep -qE '≤ *6|<= *6|at most 6|cyclomatic[^.]*6' "$REPO_ROOT/docs/CODING_CONVENTIONS.md"
  grep -qE '^THRESHOLD="\$\{MUTATION_THRESHOLD:-80\}"' "$REPO_ROOT/scripts/run-mutation.sh"
  grep -qE 'max 3|max-3|max \*\*3\*\*' "$REPO_ROOT/docs/SPEC_PIPELINE.md"

  local carve
  carve="$(section "$INDEX" 'Commit and push carve-out')"
  printf '%s\n' "$carve" | grep -qF 'spec-pr-opener'
  printf '%s\n' "$carve" | grep -qF 'main'
  printf '%s\n' "$carve" | grep -qF 'master'
  ! printf '%s\n' "$carve" | grep -qE 'spec-coder|spec-refactorer|spec-mutation-runner|spec-deployer|spec-ux'

  local g
  for g in check-orchestration check-antigravity check-skills check-agent-line-cap \
           check-governance check-stop-and-ask-matrix check-remediation-budget \
           check-post-pr-ci-loop check-pr-review; do
    run bash "$REPO_ROOT/scripts/$g.sh"
    [ "$status" -eq 0 ] || { echo "$g failed" >&2; return 1; }
  done
  run bash "$REPO_ROOT/scripts/check-antigravity.sh" --self-test
  [ "$status" -eq 0 ]
}

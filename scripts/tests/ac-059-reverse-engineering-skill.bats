#!/usr/bin/env bats
# Acceptance tests for spec 059-reverse-engineering-skill.

setup() {
  REPO_ROOT="$(cd "$(dirname "$BATS_TEST_FILENAME")/../.." && pwd)"
}

@test "AC-059-01: vendored skill files and MIT license are present" {
  [ -s "$REPO_ROOT/skills/reverse-engineering/SKILL.md" ]
  [ -s "$REPO_ROOT/skills/reverse-engineering/LICENSE" ]
  [ -s "$REPO_ROOT/skills/reverse-engineering/dsl-vm-reverse/SKILL.md" ]
  [ -s "$REPO_ROOT/skills/reverse-engineering/references/re-agent-workflow.md" ]
  grep -q "MIT License" "$REPO_ROOT/skills/reverse-engineering/LICENSE"
}

@test "AC-059-02: no executable files, symlinks, or UTF-8 BOM under vendored skill" {
  symlinks="$(find "$REPO_ROOT/skills/reverse-engineering" -type l)"
  [ -z "$symlinks" ]
  executables="$(find "$REPO_ROOT/skills/reverse-engineering" -type f -perm /111)"
  [ -z "$executables" ]
  bom_hex="$(head -c 3 "$REPO_ROOT/skills/reverse-engineering/tools-advanced.md" | od -An -tx1 | tr -d ' \n')"
  [ "$bom_hex" != "efbbbf" ]
}

@test "AC-059-03: skill validation and secrets gates pass" {
  run "$REPO_ROOT/scripts/check-skills.sh" "$REPO_ROOT"
  [ "$status" -eq 0 ]
  run "$REPO_ROOT/scripts/check-no-hardcoded-secrets.sh" "$REPO_ROOT"
  [ "$status" -eq 0 ]
}

@test "AC-059-04: upstream provenance is recorded in OFFICIAL_REFERENCES.md" {
  grep -q "https://github.com/zhaoxuya520/reverse-skill" "$REPO_ROOT/docs/OFFICIAL_REFERENCES.md"
  grep -q "b972ad0e90f26d8f044828f004da22a4a585da12" "$REPO_ROOT/docs/OFFICIAL_REFERENCES.md"
  grep -q "https://www.skillsdirectory.com/skills/zhaoxuya520-reverse-engineering" "$REPO_ROOT/docs/OFFICIAL_REFERENCES.md"
  grep -q "MIT" "$REPO_ROOT/docs/OFFICIAL_REFERENCES.md"
}

@test "AC-059-05: README.md and AGENTS.md reference the skill" {
  grep -q "reverse-engineering/" "$REPO_ROOT/README.md"
  grep -q "skills/reverse-engineering/SKILL.md" "$REPO_ROOT/AGENTS.md"
}

@test "AC-059-06: orchestration and Antigravity gates pass" {
  run "$REPO_ROOT/scripts/check-orchestration.sh" "$REPO_ROOT"
  [ "$status" -eq 0 ]
  run "$REPO_ROOT/scripts/check-antigravity.sh" "$REPO_ROOT"
  [ "$status" -eq 0 ]
}

@test "AC-059-07: full validation target passes" {
  run make -C "$REPO_ROOT" validate-all
  [ "$status" -eq 0 ]
}

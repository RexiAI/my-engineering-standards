#!/usr/bin/env bats
# autopilot-orchestrator.bats — acceptance tests for spec 035 Task 5
# (specs/035-autopilot-mode/20-acceptance/AC-035-orchestrator.md).
# The orchestrator prompt is the runtime carrier of the autopilot rules, so the
# assertions are static against agents/spec-pipeline.md.

load test_helper
bats_require_minimum_version 1.5.0

DRIVER="$REPO_ROOT/scripts/run-spec-build.sh"
DOC="$REPO_ROOT/docs/SPEC_PIPELINE.md"
SPECIFIER="$REPO_ROOT/agents/spec-specifier.md"
PR_SCRIPT="$REPO_ROOT/scripts/open-spec-pr.sh"

setup() { setup_tmpdir; }
teardown() { teardown_tmpdir; }

@test "AC-035-15 — autopilot never asks and records each resolved ask" {
  [ -f "$DRIVER" ]
  grep -qF 'autopilot-trigger.sh' "$DRIVER"
  grep -qF 'autopilot-decisions.sh' "$DRIVER"
  grep -qF 'Autopilot mode' "$SPECIFIER"
  grep -qF '45-decisions.md' "$SPECIFIER"
  grep -qiF 'question tool' "$DOC"
  grep -qF 'BLOCKED' "$DOC"
  grep -qiF 'waits for human input' "$DOC"
  grep -qiF 'Autopilot disposition' "$DOC"
  grep -qiF 'record it' "$DOC"
}

@test "AC-035-16 — the 9 never-list actions are hard refusals, never decisions" {
  # Spec 036 + ADR 0035: the never-list lives once in docs/SPEC_PIPELINE.md §Never-list;
  # scripts/open-spec-pr.sh enforces T3 prohibitions programmatically.
  run cat "$DOC"
  [[ "$output" == *"no merge"* ]]
  [[ "$output" == *"no git tag"* ]]
  [[ "$output" == *'no push to `main`/`master`'* ]]
  [[ "$output" == *"no force-push"* ]]
  [[ "$output" == *"no branch deletion"* ]]
  [[ "$output" == *"no gate-threshold change"* ]]
  [[ "$output" == *"no secret creation/rotation"* ]]
  [[ "$output" == *"no writes outside the target repo"* ]]
  [[ "$output" == *'no `git init`/submodule scaffolding'* ]]
  grep -qiF 'hard stop' "$DOC"
  grep -qiF 'refusals, not decisions' "$DOC"
  grep -qF 'reject_t3_flag' "$PR_SCRIPT"
}

@test "AC-035-17 — the queue stops at the first hard stop and writes the morning report" {
  grep -qF 'for slug in "${SLUGS[@]}"' "$DRIVER"
  grep -qF 'break' "$DRIVER"
  grep -qF 'autopilot-report.sh' "$DRIVER"
  run cat "$DOC"
  [[ "$output" == *"in queue order"* ]]
  [[ "$output" == *"first hard stop"* ]]
  [[ "$output" == *"morning report"* ]]
  [[ "$output" == *"does not skip to the next slug"* ]]
}

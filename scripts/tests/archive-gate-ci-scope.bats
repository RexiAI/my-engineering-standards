#!/usr/bin/env bats
# archive-gate-ci-scope.bats — self-CI scope for the finished-spec archive gate.
# Contract: scripts/check-specs-archived.sh runs at merge readiness (non-draft
# pull request or push to main), skipping draft PRs and non-main branch pushes
# because stage 5b opens the spec PR as a draft and stage 5d archives only
# after deploy verification. ready_for_review re-triggers Validate so an
# unarchived finished spec cannot merge. The script itself stays strict; its
# behavior is covered by check-specs-archived.bats and ac-031-archive-ordering.

load test_helper
bats_require_minimum_version 1.5.0

WORKFLOW="$REPO_ROOT/.github/workflows/self-ci.yml"

setup() { setup_tmpdir; }
teardown() { teardown_tmpdir; }

pull_request_trigger_block() {
  awk '/^  pull_request:/{f=1; next} /^  [a-z_]+:/{if(f) exit} f' "$WORKFLOW"
}

archive_step_block() {
  awk '/- name: Check finished specs are archived/{f=1; print; next}
       f && (/^      - / || /^      #/){exit}
       f{print}' "$WORKFLOW"
}

@test "archive-gate scope: self-ci pull_request trigger re-runs on ready_for_review" {
  local pr_block t
  pr_block="$(pull_request_trigger_block)"
  [ -n "$pr_block" ]
  for t in opened synchronize reopened ready_for_review; do
    run grep -qE "types:.*(^|\\[|,[[:space:]]*)${t}([,[:space:]]|\\]|$)" <<< "$pr_block"
    [ "$status" -eq 0 ]
  done
}

@test "archive-gate scope: archive step runs only on non-draft PRs and main pushes" {
  local step
  step="$(archive_step_block)"
  [ -n "$step" ]
  run grep -qF "if: (github.event_name == 'pull_request' && github.event.pull_request.draft == false) || (github.event_name == 'push' && github.ref == 'refs/heads/main')" <<< "$step"
  [ "$status" -eq 0 ]
  run grep -qF './scripts/check-specs-archived.sh' <<< "$step"
  [ "$status" -eq 0 ]
  run grep -qE '^[[:space:]]*continue-on-error:' <<< "$step"
  [ "$status" -ne 0 ]
}

@test "archive-gate scope: script stays strict when invoked directly on an unarchived finished spec" {
  local repo="$TMPDIR_HELPER/r"
  mkdir -p "$repo/specs/001-draft" "$repo/docs/changes"
  git -C "$repo" init -q
  git -C "$repo" config user.email t@e.st
  git -C "$repo" config user.name Test
  echo r > "$repo/specs/001-draft/30-report.md"
  git -C "$repo" add -A
  git -C "$repo" commit -qm i
  run bash -c "cd '$repo' && bash '$REPO_ROOT/scripts/check-specs-archived.sh'"
  [ "$status" -eq 1 ]
  [[ "$output" == *"001-draft is finished (has 30-report.md) but not archived"* ]]
}

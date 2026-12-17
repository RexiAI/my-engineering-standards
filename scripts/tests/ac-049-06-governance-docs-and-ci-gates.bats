#!/usr/bin/env bats
# ac-049-06-governance-docs-and-ci-gates.bats — acceptance tests for spec 049 Task 6
# (specs/049-two-agent-spec-pipeline/20-acceptance/AC-049-06-governance-docs-and-ci-gates.md).

load test_helper
bats_require_minimum_version 1.5.0

@test "AC-049-23 — docs/GOVERNANCE.md updates T2 carve-out and agent-to-tier table" {
  local gov="$REPO_ROOT/docs/GOVERNANCE.md"
  grep -q 'scripts/open-spec-pr.sh' "$gov"

  local table
  table="$(awk '/^### Agent-to-tier mapping/{f=1;next} f && /^##/{exit} f{print}' "$gov")"
  printf '%s\n' "$table" | grep -q 'spec-specifier'
  printf '%s\n' "$table" | grep -q 'spec-builder'
  ! printf '%s\n' "$table" | grep -qE '\|[[:space:]]*`?spec-pipeline`?[[:space:]]*\|'
  ! printf '%s\n' "$table" | grep -qE '\|[[:space:]]*`?spec-verifier`?[[:space:]]*\|'
  ! printf '%s\n' "$table" | grep -qE '\|[[:space:]]*`?spec-pr-opener`?[[:space:]]*\|'
}

@test "AC-049-24 — Pipeline docs, AGENTS.md, docs/ANTIGRAVITY.md, and ADR index reflect the 2-agent architecture" {
  local sp="$REPO_ROOT/docs/SPEC_PIPELINE.md"
  grep -q 'spec-specifier' "$sp"
  grep -q 'spec-builder' "$sp"
  grep -q 'scripts/open-spec-pr.sh' "$sp"
  grep -q 'scripts/run-spec-build.sh' "$sp"
  [ ! -e "$REPO_ROOT/docs/spec-pipeline/verifier.md" ]

  grep -q 'scripts/open-spec-pr.sh' "$REPO_ROOT/AGENTS.md"
  grep -q 'scripts/open-spec-pr.sh' "$REPO_ROOT/docs/ANTIGRAVITY.md"
  grep -q '0035-two-agent-spec-pipeline.md' "$REPO_ROOT/docs/adr/README.md"
}

@test "AC-049-25 — Core orchestration, model-env, antigravity, line-cap, skills, and doc-section-refs gates exit 0" {
  local s
  for s in \
    scripts/check-orchestration.sh \
    scripts/check-model-env.sh \
    scripts/check-antigravity.sh \
    scripts/check-agent-line-cap.sh \
    scripts/check-skills.sh \
    scripts/check-doc-section-refs.sh; do
    run bash "$REPO_ROOT/$s"
    [ "$status" -eq 0 ] || { echo "$s failed (exit $status): $output" >&2; return 1; }
  done
}

@test "AC-049-26 — Governance, matrix, remediation-budget, and post-PR CI checks exit 0" {
  local s
  for s in \
    scripts/check-governance.sh \
    scripts/check-stop-and-ask-matrix.sh \
    scripts/check-remediation-budget.sh \
    scripts/check-post-pr-ci-loop.sh \
    scripts/check-agent-loading.sh \
    scripts/check-agent-evals.sh; do
    run bash "$REPO_ROOT/$s"
    [ "$status" -eq 0 ] || { echo "$s failed (exit $status): $output" >&2; return 1; }
  done
}

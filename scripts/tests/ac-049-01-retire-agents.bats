#!/usr/bin/env bats
# ac-049-01-retire-agents.bats — acceptance tests for spec 049 Task 1
# (specs/049-two-agent-spec-pipeline/20-acceptance/AC-049-01-retire-agents.md).

load test_helper
bats_require_minimum_version 1.5.0

AGENTS="$REPO_ROOT/agents"
VARS="$REPO_ROOT/scripts/model-env.vars.sh"
RETIRED=(spec-pipeline spec-verifier spec-pr-opener)
SURVIVING_PIPELINE=(spec-specifier spec-builder)
SURVIVING_NON_PIPELINE=(pr-review e2e-runner)

@test "AC-049-01 — Retired agent files are removed while surviving agents remain" {
  local a
  for a in "${RETIRED[@]}"; do
    [ ! -e "$AGENTS/$a.md" ] || { echo "retired agents/$a.md still exists" >&2; return 1; }
  done
  for a in "${SURVIVING_PIPELINE[@]}" "${SURVIVING_NON_PIPELINE[@]}"; do
    [ -f "$AGENTS/$a.md" ] || { echo "surviving agents/$a.md missing" >&2; return 1; }
  done
  # pr-review.md and e2e-runner.md unmodified relative to HEAD
  run git -C "$REPO_ROOT" diff --name-only -- agents/pr-review.md agents/e2e-runner.md
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

@test "AC-049-02 — opencode.json defines only the surviving agent seats" {
  local f a
  for f in "$REPO_ROOT/opencode.json" "$REPO_ROOT/templates/opencode.json.bridge"; do
    for a in "${RETIRED[@]}"; do
      ! grep -q "\"$a\"" "$f" || { echo "$f still defines retired agent $a" >&2; return 1; }
    done
    for a in spec-specifier spec-builder pr-review; do
      grep -q "\"$a\"" "$f" || { echo "$f missing surviving agent $a" >&2; return 1; }
    done
  done

  # Verify each surviving agent in opencode.json uses its {env:SPEC_*_MODEL} reference
  run python3 -c '
import json, sys
data = json.load(open(sys.argv[1]))
agents = data.get("agent", {})
expected = {
    "spec-specifier": "{env:SPEC_SPECIFIER_MODEL}",
    "spec-builder": "{env:SPEC_BUILDER_MODEL}",
    "pr-review": "{env:SPEC_PR_REVIEW_MODEL}",
}
assert set(agents.keys()) == set(expected.keys()), f"keys mismatch: {list(agents.keys())}"
for k, v in expected.items():
    actual = agents[k].get("model")
    assert actual == v, f"{k} model={actual} != {v}"
' "$REPO_ROOT/opencode.json"
  [ "$status" -eq 0 ]
}

@test "AC-049-03 — Model env template and roster carry only the three surviving variables" {
  local example="$REPO_ROOT/config/model.local.env.example"
  local v
  for v in SPEC_VERIFIER_MODEL SPEC_PR_OPENER_MODEL SPEC_PIPELINE_MODEL; do
    ! grep -q "$v" "$example" || { echo "example still references $v" >&2; return 1; }
    ! grep -q "$v" "$VARS" || { echo "model-env.vars.sh still references $v" >&2; return 1; }
  done
  for v in SPEC_SPECIFIER_MODEL SPEC_BUILDER_MODEL SPEC_PR_REVIEW_MODEL; do
    grep -q "^${v}=" "$example" || { echo "example missing $v" >&2; return 1; }
  done

  run bash -c "source '$VARS'; printf '%s\n' \"\${MODEL_ENV_AGENTS[*]}\""
  [ "$status" -eq 0 ]
  [ "$output" = "spec-specifier spec-builder pr-review" ]

  run bash -c "source '$VARS'; printf '%s\n' \"\${MODEL_ENV_VARS[*]}\""
  [ "$status" -eq 0 ]
  [ "$output" = "SPEC_SPECIFIER_MODEL SPEC_BUILDER_MODEL SPEC_PR_REVIEW_MODEL" ]

  # bootstrap.sh and capabilities.tsv contain no references to retired agents
  ! grep -qE 'spec-verifier|spec-pr-opener|agents/spec-pipeline|\bspec-pipeline\b' "$REPO_ROOT/scripts/bootstrap.sh"
  ! grep -qE 'spec-verifier|spec-pr-opener|agents/spec-pipeline' "$REPO_ROOT/scripts/capabilities.tsv"
}

@test "AC-049-04 — Model-env checks pass against the 3-seat roster" {
  run bash "$REPO_ROOT/scripts/check-model-env.sh"
  [ "$status" -eq 0 ]
  run bash "$REPO_ROOT/scripts/model-env.selftest.sh"
  [ "$status" -eq 0 ]
}

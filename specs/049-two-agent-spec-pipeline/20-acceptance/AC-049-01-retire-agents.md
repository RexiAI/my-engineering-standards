# AC-049-01: Retire `spec-pipeline`, `spec-verifier`, and `spec-pr-opener` agents

## AC-049-01 — Retired agent files are removed while surviving agents remain
Given the repository's `agents/` directory
When Task 1 is complete
Then `agents/spec-pipeline.md`, `agents/spec-verifier.md`, and `agents/spec-pr-opener.md` do not exist
And `agents/spec-specifier.md`, `agents/spec-builder.md`, `agents/pr-review.md`, and `agents/e2e-runner.md` exist
And `agents/pr-review.md` and `agents/e2e-runner.md` are unmodified.

## AC-049-02 — `opencode.json` defines only the surviving agent seats
Given `opencode.json`
When its `agent` keys are inspected
Then `spec-pipeline`, `spec-verifier`, and `spec-pr-opener` are absent
And `spec-specifier`, `spec-builder`, and `pr-review` are present
And each surviving agent's `model` field uses its `{env:SPEC_*_MODEL}` reference with no literal model ID.

## AC-049-03 — Model env template and roster carry only the three surviving variables
Given `config/model.local.env.example` and `scripts/model-env.vars.sh`
When the defined `SPEC_*_MODEL` variables and agent mappings are inspected
Then `SPEC_VERIFIER_MODEL`, `SPEC_PR_OPENER_MODEL`, and `SPEC_PIPELINE_MODEL` are absent
And `SPEC_SPECIFIER_MODEL`, `SPEC_BUILDER_MODEL`, and `SPEC_PR_REVIEW_MODEL` are defined
And `scripts/bootstrap.sh` and `scripts/capabilities.tsv` contain no reference to `spec-pipeline`, `spec-verifier`, or `spec-pr-opener`.

## AC-049-04 — Model-env checks pass against the 3-seat roster
Given the updated `opencode.json`, `config/model.local.env.example`, and `scripts/model-env.vars.sh`
When `scripts/check-model-env.sh` and `scripts/model-env.selftest.sh` are executed
Then both scripts exit 0 with zero errors.

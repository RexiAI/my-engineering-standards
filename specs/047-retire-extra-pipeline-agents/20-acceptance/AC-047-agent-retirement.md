# AC-047: The extra pipeline agents are retired

## AC-047-07 — The five retired agent files are gone
Given the repository after this spec lands
Then `agents/spec-coder.md` does not exist
And `agents/spec-refactorer.md` does not exist
And `agents/spec-mutation-runner.md` does not exist
And `agents/spec-deployer.md` does not exist
And `agents/spec-ux.md` does not exist

## AC-047-08 — The surviving stage surface, model roster, and governance table agree
Given `agents/spec-*.md`
Then the stage agents are exactly `spec-specifier`, `spec-builder`,
`spec-verifier`, and `spec-pr-opener`
And `spec-pipeline` is present as the orchestrator, not as a stage
And `spec-verifier` is documented as split-mode only
Given `scripts/model-env.vars.sh`
Then `MODEL_ENV_AGENTS` is exactly `spec-specifier`, `spec-builder`,
`spec-verifier`, `spec-pr-opener`, `spec-pipeline`, and `pr-review`
And `MODEL_ENV_VARS` is exactly `SPEC_SPECIFIER_MODEL`, `SPEC_BUILDER_MODEL`,
`SPEC_VERIFIER_MODEL`, `SPEC_PR_OPENER_MODEL`, `SPEC_PIPELINE_MODEL`, and
`SPEC_PR_REVIEW_MODEL`, in agent-table order, one var per agent
And `model_env_var_for_agent` maps each of the six agents to its var and every
other agent name to the empty string
And `MODEL_ENV_PLUS_AGENTS` is a subset of `MODEL_ENV_AGENTS`
And none of `spec-coder`, `spec-refactorer`, `spec-mutation-runner`,
`spec-deployer`, or `spec-ux` appears in `MODEL_ENV_VARS`, `MODEL_ENV_AGENTS`,
or `MODEL_ENV_PLUS_AGENTS`
Given `opencode.json`, `templates/opencode.json.bridge`, and
`config/model.local.env.example`
Then each carries that same six-agent roster, with one `{env:SPEC_*_MODEL}`
reference per agent and no other agent entry
And the committed example defines exactly one value per roster var and its
comments name no retired seat
And no `SPEC_UX_MODEL`, `SPEC_CODER_MODEL`, `SPEC_REFACTORER_MODEL`,
`SPEC_MUTATION_RUNNER_MODEL`, or `SPEC_DEPLOYER_MODEL` remains in those three
files, in `agents/`, in `commands/`, in `scripts/model-env.vars.sh`,
`scripts/model-env.selftest.sh`, `scripts/model-env.runtime-check.sh`, or
`docs/spec-pipeline/model-config.md`
And test-local fixtures, `docs/adr/`, and `docs/changes/` are exempt as records
of the old cast
Given the fixture agent tables embedded in `scripts/model-env.selftest.sh` and
`scripts/model-env.runtime-check.sh`
Then both list that same six-agent roster
And the runtime check's override case keys on a surviving agent, never `spec-ux`
Given `docs/GOVERNANCE.md`'s agent-to-tier table
Then it has one row for each surviving agent
And no row exists for a retired agent
And `spec-builder` is T1, `spec-verifier` is T0, and `spec-pr-opener` is T2
Given `scripts/check-model-env.sh`, `scripts/model-env.selftest.sh`,
`scripts/check-agent-models.sh`, `scripts/check-governance.sh`,
`scripts/check-antigravity.sh`, `scripts/check-antigravity.sh --self-test`,
`scripts/check-stop-and-ask-matrix.sh`, `scripts/check-remediation-budget.sh`,
`scripts/check-post-pr-ci-loop.sh`, `scripts/check-pr-review.sh`,
`scripts/check-pr-review.selftest.sh`, and
`scripts/check-agent-doc-duplication.selftest.sh`
When they run
Then each exits 0 against the surviving four-agent cast without changing any
gate threshold
Given `bash scripts/run-bats-parallel.sh scripts/tests/*.bats`
When the full bats suite runs
Then no test fails due to a deleted agent file or retired `SPEC_*_MODEL` seat
Given the pinned opencode binary is available
When `bash scripts/model-env.runtime-check.sh <pinned-binary>` runs
Then it exits 0

## AC-047-09 — Only `spec-pr-opener` may push
Given every `agents/spec-*.md` file except `spec-pr-opener`
When its frontmatter is read
Then it declares `git push*: deny`
And it declares no catch-all `git *: allow` rule
Given `agents/spec-pr-opener.md`
Then its `git push*` rule is `ask`
And it is the only spec-pipeline file with a non-deny push rule
And no agent declares `git push*: allow`

## AC-047-10 — Only `spec-builder` may edit production code without confirmation
Given every `agents/*.md` frontmatter `permission.edit` block
Then `spec-builder` is the only agent whose rules `allow` edits outside `specs/`
And `spec-specifier` is confined to `specs/**`
And `spec-verifier` is confined to `specs/*/25-verification.md`
And `spec-pr-opener` grants only `ask` outside `specs/`, never `allow`
And `spec-builder` denies editing every gate and evidence path:
`scripts/check-*.sh`, `scripts/record-gate-run.sh`, `scripts/run-mutation.sh`,
`scripts/verify-production-deploy.sh`, `scripts/archive-spec.sh`,
`scripts/model-env.*`, `runs.jsonl`, and `specs/*/45-decisions.md`
And `scripts/check-governance.sh` asserts that deny list and exits 1 when one of
its entries is missing, so no agent can rewrite the gates

## AC-047-11 — No compatibility shim resurrects a retired role
Given `agents/` and `commands/`
When they are searched for `spec-coder`, `spec-refactorer`,
`spec-mutation-runner`, `spec-deployer`, and `spec-ux`
Then no match is found
And `docs/changes/` and `docs/adr/` are exempt as historical records
And no agent file declares a retired name in its `name:` frontmatter
Given `docs/spec-pipeline/retired-agent-map.md`
Then it lists every impacted test file, including the eighteen live-repo bats
suites and the two lite-mode suites moved to the resolver
And for every retired test case it names the surviving test that carries the
assertions, or the reason the coverage is intentionally dropped
And no deleted test lacks an entry

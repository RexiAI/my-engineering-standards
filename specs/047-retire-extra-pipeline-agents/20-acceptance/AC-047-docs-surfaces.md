# AC-047: Docs and both harness surfaces match the four-agent cast

## AC-047-37 — The stage table, artifact layout, and lite-mode section describe the surviving pipeline
Given `docs/SPEC_PIPELINE.md §Stages`
Then it lists `spec-specifier`, `spec-builder`, `spec-verifier`, and
`spec-pr-opener`
And it marks `spec-verifier` as split-mode only
And it lists the human gate
And it lists no retired stage or agent
Given the stage-file table
Then every referenced `docs/spec-pipeline/*.md` file exists
Given the artifact layout
Then it lists `32-final-audit.md`, `35-harness-issues.md`, and `40-deploy.md`
Given `docs/SPEC_PIPELINE.md §Lite mode`
Then it links `docs/spec-pipeline/harness-modes.md`
And it restates no class table
And it names `scripts/resolve-pipeline-mode.sh` as the only owner of the decision
And it names neither `scripts/lite-trigger.sh` nor `scripts/classify-spec-size.sh`

## AC-047-38 — One document owns the profile rules and the legacy aliases
Given `docs/spec-pipeline/harness-modes.md`
Then it states the class order `frontier > standard > small > unknown`
And it states the ordered rules, first match wins
And it states the split strength rule
And it states the high-risk rule: extra gates and human review, never more agents
And it states the D2 policy: `frontier` resolves to `single` on every
conformance tier including `production` and `multi-service` (extra safety comes
from deterministic gates and human review, not from adding agents)
And it documents the resolver exit codes: 0 resolved, 2 usage/invalid profile
And it states the `lite` and `full` alias mapping
Given `docs/spec-pipeline/lite-mode.md`
Then it records `lite`/`full` as compatibility aliases (`lite` → `split`,
`full` → `split`, both two agents)
And it states that neither adds an agent
And it states that ADR 0020's tier-based `lite` refusal is replaced by
capability-based `single`/`split` selection plus tier-gated checks (D2)
And it names `scripts/resolve-pipeline-mode.sh` as the only owner of the decision
And it names neither `scripts/lite-trigger.sh` nor `scripts/classify-spec-size.sh`
And no other doc restates the class-to-profile table

## AC-047-39 — Governance, the Antigravity doc, and the repo readme match the files
Given `docs/GOVERNANCE.md`
Then the agent-to-tier table lists only surviving agents
And `spec-pr-opener` is the only T2/push row
And the no-docs-mirror rule is unchanged
Given `docs/ANTIGRAVITY.md`
Then its write-capable subagent list names exactly the agents whose frontmatter
declares `tools:`
And that list matches the files in `agents/`
And its "lite vs full" prose points at the resolver instead of describing a
selection rule of its own
And no retired agent is named
Given `AGENTS.md`
Then it names no deleted agent
And its commit/push carve-out cites the builder's `30-report.md` plus the
mutation script's result
And it contains no "Mutation Runner report" phrase
Given `README.md`'s `agents/` tree
Then it lists exactly `spec-pipeline` (the orchestrator) and the four stage
agents `spec-specifier`, `spec-builder`, `spec-verifier`, and `spec-pr-opener`
And it lists no deleted agent

## AC-047-40 — The command surfaces agree, the build procedure has one owner, and no vendor id
Given `commands/spec.md` and `.agents/skills/spec/SKILL.md`
Then both describe the same specifier flow and the conditional design skill
And neither names a Stage 1.5 agent
Given `commands/build.md` and `.agents/skills/build/SKILL.md`
Then `commands/build.md` is the single canonical build procedure
And `.agents/skills/build/SKILL.md` declares only its triggers and a pointer to
it, with no restated stage list or procedure
And the stage and script names a test extracts from both files are comparable
Given `commands/autopilot.md` and `.agents/skills/autopilot/SKILL.md`
Then both name the same harness-issue path
Given `docs/spec-pipeline/audit-contract.md`'s writer table
Then it names the surviving producers: `spec-builder` for `25-verification.md`,
`30-report.md`, and `32-final-audit.md`, with the `## Mutation testing` block
appended by `scripts/run-mutation.sh`, and `spec-pr-opener` for the PR fields
And it names no deleted agent
Given the edited general docs and command surfaces
Then none contains `deepseek`, `anthropic`, `openai/`, `gpt-`, `claude-`, or
`gemini`
And `bash scripts/check-model-env.sh` exits 0
And `bash scripts/check-agent-models.sh` exits 0

## AC-047-41 — Gates and governance constraints are unchanged
Given `bash scripts/check-gate-consistency.sh`
Then it exits 0
And the complexity cap is still 6
And the mutation threshold default is still 80
And the remediation budget is still max 3 per phase
And the conformance-tier table is unchanged
Given `docs/SPEC_PIPELINE.md §Commit and push carve-out`
Then it still names `spec-pr-opener` as the only agent that commits, pushes, and
opens the draft PR
And it still forbids `main`/`master`
Given `bash scripts/check-orchestration.sh`, `bash scripts/check-antigravity.sh`,
`bash scripts/check-antigravity.sh --self-test`, `bash scripts/check-skills.sh`,
`bash scripts/check-agent-line-cap.sh`, `bash scripts/check-governance.sh`,
`bash scripts/check-stop-and-ask-matrix.sh`,
`bash scripts/check-remediation-budget.sh`,
`bash scripts/check-post-pr-ci-loop.sh`, and `bash scripts/check-pr-review.sh`
Then every one exits 0
And `bash scripts/run-bats-parallel.sh scripts/tests/*.bats` exits 0

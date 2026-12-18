# AC-051-02: Goal contract artifact contract and Specifier rules

## AC-051-04 — Contract doc states the command test and emission rule
Given `docs/spec-pipeline/goal-contract.md` exists
When the command-test rule is read
Then it says Stage 1 emits `12-goal.md` only when a yes/no verifier command can
be written
And it says a spec whose verifier command cannot be written omits `12-goal.md`
and uses SDD
And it says the Specifier never invents a verifier or a goal

## AC-051-05 — Contract doc defines the six sections and tokens
Given `docs/spec-pipeline/goal-contract.md`
When its required contract shape is read
Then it defines `## Goal`, `## Verification`, `## Guard metrics`, `## Fences`,
`## Budget`, and `## Delivery`
And `## Verification` requires an exact command, a `Verifier path:` line, a
fixed fixture/dataset, the success token `GOAL MET` and the failure token
`NOT YET`
And `## Fences` must list the verifier path
And `## Fences` requires a fenced code block with one path or glob per line
And `## Budget` names the defaults `30` attempts and `5` consecutive
non-improving attempts and stop-and-report on exhaustion
And `## Delivery` requires before/after metric and kept/discarded attempts

## AC-051-06 — Artifact layout lists the goal artifacts
Given `docs/SPEC_PIPELINE.md` §Artifact layout
When the artifact layout is read
Then it lists `12-goal.md` as the optional Stage 1 goal contract for
measurable-goal specs
And it lists `50-attempts/` as the Stage 2 attempt-record folder with one
markdown file per attempt
And the §Stage files shared-files list names
`docs/spec-pipeline/goal-contract.md`

## AC-051-07 — Specifier stage and agent carry the emission rule
Given `docs/spec-pipeline/specifier.md` and `agents/spec-specifier.md`
When the Stage 1 instructions are read
Then the stage file carries the command-test emission rule and the six required
goal-contract sections
And the stage file does not change the `10-tasks.md` or `20-acceptance/` format
And the agent file names `12-goal.md` as an optional Stage 1 output
And the agent file passes the 120-line prompt cap

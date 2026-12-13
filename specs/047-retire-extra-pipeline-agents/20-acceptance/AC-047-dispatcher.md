# AC-047: The dispatcher sequences through scripts

## AC-047-24 — The build sequence names at most two build agents
Given `commands/build.md`
When its stage list is read
Then it names `spec-builder`
And it names `spec-verifier` as split-only and optional
And it names `spec-pr-opener` for stages 5b and 5d
And it names `scripts/detect-risk-profile.sh --diff` before stage 5b
And it never names a third build agent
And in split mode the build-time agent count is exactly 2

## AC-047-25 — The command body carries no inline gate procedure
Given `commands/build.md`
Then the body is at most 70 lines
And it contains no inline list of gate commands
And every mechanical step is a named script invocation from
`scripts/resolve-pipeline-mode.sh`, `scripts/verify-production-deploy.sh`,
`scripts/archive-spec.sh`, and `scripts/check-audit-trail.sh`
And exit 2 is a usage/invalid-profile error, never a mode decision
And `bash scripts/check-orchestration.sh` exits 0

## AC-047-26 — The command is the one build procedure and the skill only points at it
Given `commands/build.md`
Then it is the single canonical build procedure
Given `.agents/skills/build/SKILL.md`
Then it declares its triggers
And it points at `commands/build.md`
And it restates no stage list, gate list, or step procedure
And the stage and script names a test extracts from both files are comparable —
the skill adds no procedure the command does not own
And neither names a retired agent

## AC-047-27 — Archiving is scripted, embeds the evidence, and runs before the push
Given the stage 5d procedure
Then it invokes `scripts/archive-spec.sh <slug>`
And the archive move is performed by that script
And `spec-pr-opener` only commits and pushes the archived state
And no archival agent exists under `agents/`
And `docs/SPEC_PIPELINE.md` names the script, not an agent, for archiving
Given a finished spec whose folder carries `32-final-audit.md` and
`35-harness-issues.md`
Then the archived `docs/changes/NNN-slug.md` embeds both
And a folder without them still archives

## AC-047-28 — The archive script requires deploy evidence and names no deleted agent
Given `specs/NNN-slug/40-deploy.md` is missing
When `bash scripts/archive-spec.sh NNN-slug` runs
Then it exits 1
And `specs/NNN-slug/` still exists
Given `40-deploy.md` carries `Verdict: FAIL`
Then it exits 1
Given `40-deploy.md` carries `Verdict: PASS` or `Verdict: SKIP`
Then it exits 0
And `docs/changes/NNN-slug.md` exists
Given the script's refusal text
Then it names the builder's `30-report.md` and the `## Mutation testing` block
appended by `scripts/run-mutation.sh` as the producer
And it names neither a mutation agent nor any other deleted agent

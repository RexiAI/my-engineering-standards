# AC-051-04: Builder goal loop, attempt records, permissions, and report

## AC-051-11 — Builder runs the bounded keep-or-discard loop
Given `docs/spec-pipeline/builder.md`
When the goal-loop procedure is read
Then it says to run the verifier once before edits to capture the baseline
And for each attempt it says: change code, run the verifier, keep only when the
primary metric improves and guard metrics stay green, otherwise discard and
restore the pre-attempt state from the attempt's saved diff
And it says every attempt is logged
And it says the builder never edits `12-goal.md`, the verifier command/script,
fenced paths, or guard-metric tests

## AC-051-12 — Stop conditions and independent budget
Given the builder goal-loop procedure
When its stop conditions are read
Then it stops on `GOAL MET`, after `30` attempts, or after `5` consecutive
non-improving attempts, whichever comes first
And exhaustion stops the loop and reports instead of continuing automatically
And the goal-loop budget is stated as independent of and not consuming the
max-3 Phase 1/2/3 remediation budgets

## AC-051-13 — Attempt records are one markdown file per attempt
Given the builder goal-loop rules
When the attempt-record contract is read
Then each attempt is a markdown file at
`specs/NNN-slug/50-attempts/NN-<slug>.md` with a two-digit attempt number and
lowercase kebab slug
And each file carries the labels `Strategy:`, `Metric before:`, `Metric after:`,
`Decision:` with `kept` or `discarded`, `Files touched:`, and a `Diff:` fenced
block with the attempted patch (empty when no tracked file changed)
And the builder restores the pre-attempt state from that saved diff
And a new attempt adds a new file instead of overwriting an existing one

## AC-051-14 — Report carries the goal evidence
Given `docs/spec-pipeline/builder.md` and
`docs/spec-pipeline/audit-contract.md`
When the report requirements are read
Then when `12-goal.md` exists, `30-report.md` requires a `## Goal` section
And that section records the baseline, final metric, attempt count,
kept/discarded counts, and final verifier output

## AC-051-15 — Builder permissions and prompt cap
Given `opencode.json` and `agents/spec-builder.md`
When the builder's edit permissions are read
Then editing `specs/*/12-goal.md` is denied
And editing `**/goal-verify*` is denied
And editing `specs/*/50-attempts/**` is not denied
And `agents/spec-builder.md` states the goal-loop rules and the never-edit rule
And `scripts/check-agent-line-cap.sh` passes

# AC-047: `spec-builder` absorbs Coder and Refactorer

## AC-047-01 — The agent file is a valid Antigravity/OpenCode subagent
Given `agents/spec-builder.md`
Then its frontmatter carries `mode: subagent`
And it carries `subagent: true` and `mainAgent: false`
And it carries an Antigravity `tools:` list
And it carries no `model:` key

## AC-047-02 — The builder cannot reach the informal spec, the acceptance file, or a gate
Given `agents/spec-builder.md` frontmatter
Then reading `specs/*/00-informal.md` is denied
And editing `specs/*/20-acceptance/**` is denied
And editing `**/check-code-principles.sh`, `**/pmd*.xml`,
`**/*golangci*.yml`, and `**/.eslintrc*` is denied
And editing every gate and evidence path is denied: `scripts/check-*.sh`,
`scripts/record-gate-run.sh`, `scripts/run-mutation.sh`,
`scripts/verify-production-deploy.sh`, `scripts/archive-spec.sh`,
`scripts/model-env.*`, `runs.jsonl`, and `specs/*/45-decisions.md`
And `git push*` is denied
And no subagent-spawning permission is granted
And the prompt forbids opening the PR and spawning helper agents

## AC-047-03 — The prompt carries the six required sections inside the line cap
Given `agents/spec-builder.md`
Then it contains `## Goal`, `## Why`, `## Completion criteria`, `## Gates`,
`## Final audit`, and `## Stop conditions`
And `bash scripts/check-agent-line-cap.sh` exits 0 on it
And the file is at most 120 lines

## AC-047-04 — Structure is a completion criterion, not a later stage
Given `agents/spec-builder.md` `## Completion criteria`
Then it names cyclomatic complexity at or below 6
And it names the CRAP metric
And it names duplication
And it names property tests on `production` and `multi-service` tiers
And it names scenario traceability
And it names the hardcoded-secrets gate
And none of those is described as a handoff to another agent

## AC-047-05 — Gate evidence comes from a script, never from prose
Given `agents/spec-builder.md` `## Gates`
Then each gate is named by id and script path
And gate execution is recorded through `scripts/record-gate-run.sh`
And the prompt forbids writing `PASS` for a gate whose script output the builder
did not observe
And it forbids declaring a gate green without its `command:`, `exit:`, and
`at:` fields
And the prompt requires the builder to write all five `## Evidence:` blocks
`scripts/check-audit-trail.sh` requires — scenario traceability, full test
suite, complexity gate, design-principles gate, and scenario-to-behavior spot
check — each carrying `command:`, `exit:`, `at:`, and non-empty raw output
And it requires the "no unaccounted behavior" finding line alongside them
And it requires `bash scripts/check-audit-trail.sh <slug>` to exit 0 before the
builder reports the task done

## AC-047-06 — The final audit precedes the first fix, and the report has one owner
Given a builder run
Then it writes `specs/NNN-slug/32-final-audit.md` before its first fix
And the file carries `## Incomplete`, `## Assumed without checking`, and
`## Not exercised`
And each entry is resolved or justified in `specs/NNN-slug/30-report.md`
And the builder writes `30-report.md` — complexity summary, gate results, final
test status, and (on a split run) the resolver's `Verifier strength:` verdict
And only `scripts/run-mutation.sh --evidence` appends the `## Mutation testing`
block, and no agent writes or rewrites that block
And `## Stop conditions` names: blocking ambiguity → human gate; the same gate
failing twice → one solo-to-split escalation or stop; a risk path → risk gates
and human review
And the prompt states the audit file survives context compaction

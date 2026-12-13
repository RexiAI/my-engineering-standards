# AC-047: The four pipeline agents load in the OpenCode runtime

## AC-047-42 — The four agents load in the pinned runtime
Given the pinned OpenCode binary that self-ci downloads
When the runtime probe runs for `spec-specifier`, `spec-builder`,
`spec-verifier`, and `spec-pr-opener`
Then each probe exits 0 and names the requested agent
And the definition OpenCode reads does not declare `tools:` as a YAML list
And a fixture whose only definition is a tools-list-only agent is not loadable
And the probe runs as a blocking step in the self-ci job that installs the pinned
binary, with no `continue-on-error`
And a missing binary in that job fails the job
And a local run without a binary may print a `SKIP` notice and exit 0, but that
does not satisfy this scenario — the acceptance is the self-ci probe
And there is no `SKIP`-and-pass path inside the self-ci job, and no opt-in or
task-report limitation that substitutes for the probe

## AC-047-43 — A structural gate proves loadability and bites on the negative fixture
Given `scripts/check-agent-loading.sh`
When it runs against this repo
Then it exits 0
And with a definition that has no OpenCode-loadable surface it exits 1
And with a missing tool or fixture it exits 2
And it prints `FAIL AC-047-<NN> — <path>: <reason>` for each finding
Given `scripts/check-agent-loading.sh --self-test`
Then a config-reference fixture is accepted
And a tools-list-only fixture with no OpenCode surface is rejected
And `.github/workflows/self-ci.yml` runs the gate and its `--self-test` with no
`continue-on-error`

## AC-047-44 — One canonical prompt per agent, Antigravity still intact
Given each of the four agents
Then its prompt body exists in exactly one file, `agents/<name>.md`
And the OpenCode definition contains only a `{file:agents/<name>.md}` prompt
reference and no inline prompt body
And a deterministic extraction of the definition's prompt body yields an empty
string — no prose, no copied section, no reformatted copy
And `templates/opencode.json.bridge` carries the same reference with the
child-relative `.standards/agents/<name>.md` path
And `agents/<name>.md` still declares `subagent: true`, `mainAgent: false`, and
the Antigravity `tools:` list
And `bash scripts/check-antigravity.sh` exits 0
And `bash scripts/check-antigravity.sh --self-test` exits 0
And `bash scripts/check-agent-models.sh` exits 0, with no `model:` key in any
agent definition (ADR 0011)

## AC-047-45 — Permission semantics survive the second surface
Given the definition OpenCode loads for each agent
Then `spec-verifier` has no `allow` or `ask` edit rule outside
`specs/*/25-verification.md` and denies `git push*`
And `spec-pr-opener` is the only agent whose `git push*` rule is `ask`
And `spec-builder` allows implementation edits and denies
`specs/*/20-acceptance/**`, the gate-config paths, and every gate and evidence
path named in AC-047-02
And `spec-specifier` is confined to `specs/**`
And every deny and allow rule in the canonical frontmatter exists with the same
value on the OpenCode surface — full parity, not overlap
And a missing key on the OpenCode surface is a finding, not a tolerated gap
And `bash scripts/check-governance.sh` exits 0

## AC-047-46 — The dual-surface decision is recorded and the gates stay green
Given ADR 0030 records that OpenCode drops agents whose `tools:` is a YAML list
Then a new ADR at the next free number after Spec 046's ADR records the
dual-surface decision
And it is written from `templates/ADR.md` and `## Status` reads `Proposed`
And its alternatives table rejects at least three options, each with one pro and
one con
And `docs/adr/README.md` gains exactly one row for it
And ADR 0030's row reads `amended by <new number>`, resolving to that file
And `bash scripts/check-governance.sh` exits 0
And `bash scripts/check-gate-consistency.sh` exits 0
And `bash scripts/check-model-env.sh` exits 0
And no existing gate script changes a threshold

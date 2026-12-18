# AC-051-05: Deterministic goal-contract gate wired into the pipeline

## AC-051-16 — Gate is a no-op without a goal contract
Given `scripts/check-goal-contract.sh` is executable
When it runs for a slug whose `specs/<slug>/12-goal.md` does not exist
Then it exits `0`
And it reports that there is no goal contract to check

## AC-051-17 — Gate rejects a malformed goal contract
Given a spec folder with `12-goal.md`
When a required section is missing or empty
Or `## Verification` lacks a non-empty `Verifier path:` line
Or the verifier path is not listed in `## Fences`
Or `## Verification` lacks `GOAL MET` or `NOT YET`
Or the `## Fences` fenced block is empty
Or `## Budget` lacks an attempt cap or stall rule
Or a `50-attempts/*.md` file lacks `Strategy:`, `Metric before:`,
`Metric after:`, `Files touched:` or carries a `Decision:` other than `kept`
or `discarded`
Or `30-report.md` exists without a non-empty `## Goal` section
Then the gate exits `1`
And prints a `FAIL` line naming the violated check

## AC-051-18 — Gate checks fences before passing and fails closed without a base
Given a temporary git repository with a base commit and a spec `12-goal.md`
whose `## Fences` lists `tests/`
When the diff against the base ref and untracked files includes a path under
`tests/`
Then the gate exits `1` and names the fenced path
When the base ref cannot be resolved
Then the gate exits `2`, never `0`

## AC-051-19 — Gate is wired into the build driver and gate lists
Given `scripts/run-spec-build.sh`
When its local gate set is read
Then `run_one_local_gate` has a `goal-contract` case calling
`scripts/check-goal-contract.sh` with the slug
And `run_phase1_loop` includes `goal-contract` in its gates array
And `SPEC_GOAL_CONTRACT_CMD` overrides the script path
And `commands/build.md`, `agents/spec-builder.md`, and
`docs/spec-pipeline/builder.md` name gate id `goal-contract` and
`scripts/check-goal-contract.sh`
And `scripts/tests/run-spec-build.bats` stubs the script and asserts the gate
runs

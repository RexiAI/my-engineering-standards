# AC-057: Driver fails stage 1 without 10-tasks.md

## AC-057-04 — Missing 10-tasks.md stops the driver
Given a spec folder with only `00-informal.md`
And a stubbed `opencode` that exits 0 and writes no files
When `scripts/run-spec-build.sh` runs stage 1 for that slug in autopilot
Then the exit status is non-zero
And stderr contains `stage 1 (spec-specifier) ended without specs/<slug>/10-tasks.md`
And no stage 2 invocation occurs

## AC-057-05 — Present artifacts let the driver continue
Given a stubbed `opencode` that writes `10-tasks.md` and `20-acceptance/AC-x.md`
When `scripts/run-spec-build.sh` runs stage 1 for that slug in autopilot
Then stderr does not contain `ended without`
And the driver proceeds to stage 2

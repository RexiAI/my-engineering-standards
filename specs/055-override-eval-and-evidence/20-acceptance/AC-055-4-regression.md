# AC-055 (Task 4): Regression and size

## AC-055-16 — Existing suites stay green
Given the change applied
When `bats scripts/tests/child-repo-gate-defaults.bats scripts/tests/run-spec-build.bats` runs
Then it exits 0

## AC-055-17 — PR stays under 400 changed lines
Given the spec branch
When `git diff --shortstat <base>...HEAD` is computed
Then insertions plus deletions is below 400

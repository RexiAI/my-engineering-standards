# AC-054: `tests` gate wiring and command recording

## AC-054-21 — no detected command fails the tests gate explicitly
Given a spec workspace in an empty fixture repo with `SPEC_TEST_CMD` unset
When the `tests` gate runs
Then the gate exit status is non-zero
And the gate output file contains `tests: no test command detected; set SPEC_TEST_CMD`
And no test command is executed

## AC-054-22 — gate output names the resolved test command
Given a fixture repo whose root has a `package.json` with a passing `test` script
When the `tests` gate runs
Then the gate exit status is 0
And the gate output file contains the line `tests: command: npm test`

## AC-054-23 — failing-gate evidence names the resolved test command
Given a resolved test command that exits non-zero
When the `tests` gate fails during a `scripts/run-spec-build.sh` run
Then the failing-gate evidence passed to the builder contains the gate id `tests`
And the evidence contains the line `tests: command: <resolved command>` with the exact resolved command string
And the `30-report.md` gate evidence records that command line

# AC-055 (Task 3): Tests-gate evidence names the resolved command

## AC-055-13 — Override command named on failure
Given `SPEC_TEST_CMD="echo boom && false"`
When the tests gate fails and fix evidence is passed to the builder
Then `SPEC_FIX_EVIDENCE` contains `tests gate: echo boom && false`
And the line appears before `boom`

## AC-055-14 — Detected command named when no override
Given `SPEC_TEST_CMD` unset and a child repo where `test-cmd` resolves to `uv run pytest`
When the tests gate runs
Then the first line of the gate output is `tests gate: uv run pytest`

## AC-055-15 — Line written on pass too
Given `SPEC_TEST_CMD="true"`
When the tests gate passes
Then the first line of the gate output is `tests gate: true`

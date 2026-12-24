# AC-056 (Task 3): Resume command on stop

## AC-056-10 — Stop after 5b names resume command
Given stubs where stage 5b succeeds and stage 5c (SPEC_DEPLOY_CMD) fails every attempt
When `run-spec-build.sh <slug>` stops
Then the last stderr line is `Resume with: scripts/run-spec-build.sh --resume <slug>`

## AC-056-11 — Stop before 5b does not
Given stubs where the mutation gate fails before 5b
When `run-spec-build.sh <slug>` stops
Then stderr does not contain `--resume`

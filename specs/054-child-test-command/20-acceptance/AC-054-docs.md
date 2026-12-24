# AC-054: Documentation updates

## AC-054-24 — builder stage doc documents tests gate resolution
Given `docs/spec-pipeline/builder.md`
When it is read
Then it documents the six ordered test-command detection rules
And it names `resolve_test_cmd`
And it states the no-detection message `tests: no test command detected; set SPEC_TEST_CMD`
And it states that `SPEC_*_CMD` overrides are executed with `bash -c`

## AC-054-25 — build command gate list includes the tests gate
Given `commands/build.md`
When its `# Gates` section is read
Then it lists the `tests` gate id
And names `scripts/run-spec-build.sh` and the `SPEC_TEST_CMD` override for that gate

## AC-054-26 — archived 051 gate heading no longer quotes the retired default
Given `docs/changes/051-goal-driven-development.md`
When it is read
Then the literal string `` `SPEC_TEST_CMD` (`bats scripts/tests`) `` no longer appears
And the `tests` gate heading describes the resolved test command instead

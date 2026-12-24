# AC-055 (Task 1): Overrides are shell-evaluated by one helper

## AC-055-01 — Principles override with `&&` runs both commands
Given `SPEC_PRINCIPLES_CMD="echo a >> calls && echo b >> calls"`
When the complexity-and-principles gate runs
Then the calls file contains line `a` followed by line `b`
And the gate passes

## AC-055-02 — Test override with a pipe
Given `SPEC_TEST_CMD="printf 'x\n' | grep -q x"`
When the tests gate runs
Then the gate passes
And with `SPEC_TEST_CMD="printf 'x\n' | grep -q y"` the gate fails

## AC-055-03 — Builder override with a quoted argument containing spaces
Given `SPEC_BUILDER_CMD="<stub> 'two words'"` where the stub records each argument on its own line
When the driver invokes the builder for slug `001-x`
Then the stub records exactly two arguments: `two words` then `001-x`

## AC-055-04 — Bare path override still receives the slug
Given `SPEC_BUILDER_CMD` and `SPEC_SPECIFIER_CMD` set to bare executable paths
When the driver runs for slug `001-x`
Then each stub receives exactly one argument, `001-x`

## AC-055-05 — Override exit status propagates
Given `SPEC_PRINCIPLES_CMD="true && false"`
When the complexity-and-principles gate runs
Then the gate is reported failed

## AC-055-06 — No unquoted override command words remain
Given `scripts/run-spec-build.sh`
When it is searched for an unquoted `$SPEC_*_CMD`, `$cmd`, or `${SPEC_*_CMD:-` used as a command word
Then there are no matches outside the single helper

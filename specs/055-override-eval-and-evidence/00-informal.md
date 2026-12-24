# 055 — Shell-evaluated gate overrides, npm e2e, resolved test command in evidence

Builds on ADR 0037 (#146): `scripts/spec-gate-defaults.sh` stays the single place that
detects the test command. Do not add a second detector in `run-spec-build.sh`.

## Problem 1: overrides are word-split
In `scripts/run-spec-build.sh` the tests gate runs `bash -c "$test_cmd"`, but other
overrides are expanded unquoted or called as one word, e.g. `$SPEC_PRINCIPLES_CMD`,
`$cmd` in `principles_budget`, `${SPEC_BRIDGE_CMD:-...}`, `"$SPEC_BUILDER_CMD" "$slug"`,
`"$SPEC_SPECIFIER_CMD" "$slug"`, and the trace/secrets/audit/goal overrides.
`SPEC_PRINCIPLES_CMD="a && b"` passes `&&` as an argument; a quoted argument with
spaces breaks.

Fix: one helper that shell-evaluates an override and appends the driver's arguments
(quoted) — e.g. `bash -c "$cmd \"\$@\"" _ "$@"` — used by every `SPEC_*_CMD`. A bare
executable path keeps receiving the driver arguments exactly as today.

## Problem 2: Node repos with e2e tests
`spec-gate-defaults.sh test-cmd` returns `npm test` for any package.json. When
package.json has a `test:e2e` script, return `npm test && npm run test:e2e`.
When package.json has no `test` script at all, fall through to the next rule
(currently it returns `npm test`, which fails with "Missing script").

## Problem 3: evidence does not say which command ran
The tests gate output/evidence must name the resolved command (override or detected),
e.g. first line `tests gate: <command>`.

## Acceptance
- `SPEC_PRINCIPLES_CMD`, `SPEC_TEST_CMD`, `SPEC_BUILDER_CMD` with `&&`, pipes and quoted
  args behave as in a shell; bare paths still receive the slug.
- package.json with `test` + `test:e2e` → both; without `test` → next rule.
- Tests gate output starts with the resolved command.
- Existing `scripts/tests/child-repo-gate-defaults.bats` and `run-spec-build.bats` stay green.
- Keep the PR under 400 changed lines.

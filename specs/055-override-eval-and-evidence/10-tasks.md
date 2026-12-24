# 055 — Tasks: shell-evaluated gate overrides, npm e2e, resolved test command in evidence

Source: `00-informal.md`. Builds on ADR 0037: `scripts/spec-gate-defaults.sh` remains the
only test-command detector; `scripts/run-spec-build.sh` must not gain a second one.

Design: skipped (no UI surface)

Goal contract: none (SDD) — no yes/no numeric verifier exists; see `45-decisions.md`.

Autopilot: true — decisions recorded in `45-decisions.md`.

## Task 1 — Single override-evaluation helper in `run-spec-build.sh`

Files: `scripts/run-spec-build.sh`, `scripts/tests/run-spec-build.bats`.

- Exactly one function in `scripts/run-spec-build.sh` evaluates an override string with
  `bash -c` and forwards the driver's arguments quoted (`bash -c "$cmd \"\$@\"" _ "$@"`
  or equivalent that preserves each argument as one word).
- Every `SPEC_*_CMD` override read by the driver is invoked through that helper:
  `SPEC_JUDGMENT_CMD`, `SPEC_SPECIFIER_CMD`, `SPEC_BUILDER_CMD`, `SPEC_TEST_CMD`,
  `SPEC_TRACEABILITY_CMD`, `SPEC_PRINCIPLES_CMD`, `SPEC_BUDGET_CMD`, `SPEC_BRIDGE_CMD`,
  `SPEC_SECRETS_CMD`, `SPEC_AUDIT_CMD`, `SPEC_GOAL_CONTRACT_CMD`, `SPEC_RISK_CMD`,
  `SPEC_MUTATION_CMD`, `SPEC_PR_CMD`, `SPEC_CI_CHECK_CMD`, `SPEC_DEPLOY_CMD`.
- No unquoted `$SPEC_*_CMD`, `$cmd`, or `${SPEC_*_CMD:-...}` expansion is used as a
  command word anywhere in the file (grep-checkable).
- An override containing `&&`, `|`, or a quoted argument with spaces runs as the shell
  would run it.
- A bare executable path override receives the same arguments, in the same order, as
  before this change (e.g. `$slug` for builder/specifier, `--spec $slug` for traceability).
- The exit status of the evaluated override is the status seen by the driver.
- Scenarios: `20-acceptance/AC-055-1-override-helper.md` (AC-055-01..06).

## Task 2 — Node test-command detection: `test:e2e` and missing `test`

Files: `scripts/spec-gate-defaults.sh`, `scripts/tests/child-repo-gate-defaults.bats`.

- "Has script X" means key `X` exists in the top-level `"scripts"` object of
  `package.json` (a `"test"` string elsewhere does not count).
- `package.json` with `test` and `test:e2e` → `test-cmd` prints `npm test && npm run test:e2e`.
- `package.json` with `test` and no `test:e2e` → prints `npm test` (unchanged).
- `package.json` without a `test` script → the Node rule does not match; detection
  continues with the next rule (`go.mod`, `pom.xml`, …) and, if none match, exits 1
  with the existing error.
- Python rule keeps precedence over Node; header comment documents the new Node behavior.
- No test-command detection is added to `run-spec-build.sh`.
- Scenarios: `20-acceptance/AC-055-2-node-test-cmd.md` (AC-055-07..12).

## Task 3 — Tests-gate evidence names the resolved command

Files: `scripts/run-spec-build.sh`, `scripts/tests/run-spec-build.bats`.

- The tests gate writes `tests gate: <resolved command>` as the first line of its output
  file, before the command's own output, on both pass and fail.
- `<resolved command>` is `SPEC_TEST_CMD` verbatim when set, else the output of
  `spec-gate-defaults.sh test-cmd` (or the existing `false # no test stack detected…` fallback).
- When the tests gate fails, `SPEC_FIX_EVIDENCE` handed to the builder contains that line.
- Scenarios: `20-acceptance/AC-055-3-tests-gate-evidence.md` (AC-055-13..15).

## Task 4 — Regression and size constraints

- `bats scripts/tests/child-repo-gate-defaults.bats scripts/tests/run-spec-build.bats` exits 0
  (existing tests unmodified in intent; ADR0037-02 may only gain assertions).
- `git diff --stat <base>...HEAD` total changed lines < 400.
- Scenarios: `20-acceptance/AC-055-4-regression.md` (AC-055-16..17).

## Open questions

None blocking. Ambiguities resolved under autopilot — see `45-decisions.md`.

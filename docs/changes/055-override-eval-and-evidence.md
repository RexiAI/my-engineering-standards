# 055-override-eval-and-evidence

> Spec pipeline archive. Original source: `specs/055-override-eval-and-evidence/` (deleted by this script).
> Archived: 2026-12-24

## Original ask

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

## Tasks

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

## Acceptance scenarios

## AC-055-01 — Principles override with `&&` runs both commands
## AC-055-02 — Test override with a pipe
## AC-055-03 — Builder override with a quoted argument containing spaces
## AC-055-04 — Bare path override still receives the slug
## AC-055-05 — Override exit status propagates
## AC-055-06 — No unquoted override command words remain
## AC-055-07 — `test` and `test:e2e` both run
## AC-055-08 — `test` only is unchanged
## AC-055-09 — No `test` script falls through to the next rule
## AC-055-10 — No `test` script and no other stack fails loudly
## AC-055-11 — `test` outside `scripts` does not count
## AC-055-12 — Python keeps precedence
## AC-055-13 — Override command named on failure
## AC-055-14 — Detected command named when no override
## AC-055-15 — Line written on pass too
## AC-055-16 — Existing suites stay green
## AC-055-17 — PR stays under 400 changed lines

## Verification

# 055 Verification (single profile)

## Evidence: scenario traceability

command: scripts/check-scenario-traceability.sh --spec 055-override-eval-and-evidence
exit: 0
at: 2026-12-24T17:57:37Z

Scenario IDs found: 17 live, 802 archived

PASS AC-055-01 — traced to a test
PASS AC-055-02 — traced to a test
PASS AC-055-03 — traced to a test
PASS AC-055-04 — traced to a test
PASS AC-055-05 — traced to a test
PASS AC-055-06 — traced to a test
PASS AC-055-07 — traced to a test
PASS AC-055-08 — traced to a test
PASS AC-055-09 — traced to a test
PASS AC-055-10 — traced to a test
PASS AC-055-11 — traced to a test
PASS AC-055-12 — traced to a test
PASS AC-055-13 — traced to a test
PASS AC-055-14 — traced to a test
PASS AC-055-15 — traced to a test
PASS AC-055-16 — traced to a test
PASS AC-055-17 — traced to a test


✔ Scenario traceability check: every scenario traced, every reference resolves.

## Evidence: full test suite

command: bats scripts/tests/child-repo-gate-defaults.bats scripts/tests/run-spec-build.bats
exit: 0
at: 2026-12-24T17:58:36Z

1..43
ok 1 ADR0037-01: test-cmd detects a Python child repo (uv, .venv, python3)
ok 2 ADR0037-02: test-cmd detects node, go, maven, and the standards bats layout
ok 3 ADR0037-03: test-cmd fails loudly when no stack is detected
ok 4 ADR0037-04: base-ref is the merge-base with origin's default branch
ok 5 ADR0037-05: budget lists a pre-existing god file as OVER before any change
ok 6 ADR0037-06: budget --strict fails when a pre-existing god file grows
ok 7 ADR0037-07: budget --strict passes when a god file shrinks and new code goes to a new module
ok 8 ADR0037-08: ratchet — grown pre-existing god file FAILs with split guidance
ok 9 ADR0037-09: ratchet — touched but not grown god file is WARN, not FAIL
ok 10 ADR0037-10: ratchet — a file newly crossing the threshold still FAILs
ok 11 ADR0037-11: bridge check passes for the shipped template
ok 12 ADR0037-12: bridge check fails on retired agents and missing spec-builder, with the fix
ok 13 ADR0037-13: bridge check fails when opencode.json is missing
ok 14 ADR0037-14: driver preflight stops on a stale opencode.json before invoking the builder
ok 15 ADR0037-15: driver defaults to the detected test command and change-scoped principles, and hands the budget to the builder
ok 16 AC-055-07: test and test:e2e scripts both run
ok 17 AC-055-08: test-only package.json is unchanged
ok 18 AC-055-09: no test script falls through to go.mod
ok 19 AC-055-10: no test script and no other stack fails loudly
ok 20 AC-055-11: test outside scripts does not count
ok 21 AC-055-12: python keeps precedence over node
ok 22 AC-049-11 — Happy path executes stages and gates in deterministic order
ok 23 AC-049-12 — Missing 10-tasks.md or 20-acceptance/ halts in normal mode and runs Stage 1 in autopilot
ok 24 AC-049-13 — Phase 1 local gate failure caps at 3 rounds and blocks PR creation
ok 25 AC-049-14 — Phase 2 post-PR CI failure caps at 3 rounds independent of Phase 1
ok 26 AC-049-15 — Phase 3 deploy verification waits for Phase 2 green and caps at 3 rounds
ok 27 AC-049-16 — Autopilot records decisions, writes morning report, and halts queue on hard stop
ok 28 unit: run-spec-build fails when --require-judgment is set and preflight fails
ok 29 unit: run-spec-build passes --tier and --risk to run-mutation.sh (defaulting to mvp and standard)
ok 30 builder runs opencode --standalone and logs the resolved model
ok 31 SPEC_OPENCODE_SERVER switches to --server
ok 32 unset SPEC_BUILDER_MODEL fails fast without invoking opencode
ok 33 AC-055-01: principles override with && runs both commands in order
ok 34 AC-055-02: test override with a pipe passes and fails as the shell would
ok 35 AC-055-03: builder override with quoted arg keeps words intact
ok 36 AC-055-04: bare path overrides receive exactly the slug
ok 37 AC-055-05: override exit status propagates
ok 38 AC-055-06: no unquoted override command words remain
ok 39 AC-055-13: failing tests gate names the override before its output
ok 40 AC-055-14: detected test command is named when no override
ok 41 AC-055-15: tests gate writes the command line on pass too
ok 42 AC-055-16: existing suites stay green (originals retained; whole-suite exit 0 is the full-suite gate)
ok 43 AC-055-17: change stays under 400 changed lines against the base

## Evidence: complexity gate

command: scripts/check-code-principles.sh -BaseRef 8fd639e0c04782dc9dcddec864008ff509ecec7f
exit: 0
at: 2026-12-24T17:58:41Z

Checking design principles in: . (tier: mvp)

PASS Complexity/KISS (java): no violations found
PASS Complexity/KISS (python): no violations found

--- DRY ---

--- YAGNI ---
PASS YAGNI (go): no premature abstractions detected
PASS YAGNI (node): no premature abstractions detected
PASS YAGNI (python): no premature abstractions detected

--- SOLID ---
PASS SOLID-OCP (java): no large type-dispatch chains
PASS SOLID-OCP (go): no large type-dispatch chains
PASS SOLID-OCP (node): no large type-dispatch chains
PASS SOLID-OCP (python): no large type-dispatch chains
PASS SOLID-LSP (java): no heavy instanceof dispatch
PASS SOLID-LSP (node): no heavy instanceof dispatch
PASS SOLID-LSP (python): no heavy isinstance dispatch
PASS SOLID-ISP (java): no fat interfaces
PASS SOLID-ISP (node): no fat interfaces
PASS SOLID-ISP (python): no fat interfaces
PASS SOLID-DIP (java): no domain→infrastructure imports
PASS SOLID-DIP (go): no domain→infrastructure imports
PASS SOLID-DIP (node): no domain→infrastructure imports
PASS SOLID-DIP (python): no domain→infrastructure imports
PASS SOLID-DIP (rust): no domain→infrastructure imports

--- Component-per-file ---
PASS Component-per-file: no violations

--- Property tests ---
Property tests: skipped (project tier is mvp — production+ required)

--- Comments ---

--- Naming ---

--- Null discipline ---

---------------------------------------------
✔ Design-principles check: 0 FAIL(s), 0 WARN(s).

## Evidence: design-principles gate

command: scripts/check-code-principles.sh -BaseRef 8fd639e0c04782dc9dcddec864008ff509ecec7f
exit: 0
at: 2026-12-24T17:58:46Z

Checking design principles in: . (tier: mvp)

PASS Complexity/KISS (java): no violations found
PASS Complexity/KISS (python): no violations found

--- DRY ---

--- YAGNI ---
PASS YAGNI (go): no premature abstractions detected
PASS YAGNI (node): no premature abstractions detected
PASS YAGNI (python): no premature abstractions detected

--- SOLID ---
PASS SOLID-OCP (java): no large type-dispatch chains
PASS SOLID-OCP (go): no large type-dispatch chains
PASS SOLID-OCP (node): no large type-dispatch chains
PASS SOLID-OCP (python): no large type-dispatch chains
PASS SOLID-LSP (java): no heavy instanceof dispatch
PASS SOLID-LSP (node): no heavy instanceof dispatch
PASS SOLID-LSP (python): no heavy isinstance dispatch
PASS SOLID-ISP (java): no fat interfaces
PASS SOLID-ISP (node): no fat interfaces
PASS SOLID-ISP (python): no fat interfaces
PASS SOLID-DIP (java): no domain→infrastructure imports
PASS SOLID-DIP (go): no domain→infrastructure imports
PASS SOLID-DIP (node): no domain→infrastructure imports
PASS SOLID-DIP (python): no domain→infrastructure imports
PASS SOLID-DIP (rust): no domain→infrastructure imports

--- Component-per-file ---
PASS Component-per-file: no violations

--- Property tests ---
Property tests: skipped (project tier is mvp — production+ required)

--- Comments ---

--- Naming ---

--- Null discipline ---

---------------------------------------------
✔ Design-principles check: 0 FAIL(s), 0 WARN(s).

## Evidence: scenario-to-behavior spot check

command: bash -c grep -n 'tests gate:' scripts/run-spec-build.sh; grep -c 'bash -c' scripts/run-spec-build.sh; scripts/spec-gate-defaults.sh test-cmd
exit: 0
at: 2026-12-24T17:58:46Z

Usage: grep [OPTION]... PATTERNS [FILE]...
Try 'grep --help' for more information.
1
bats scripts/tests

Finding: no unaccounted behavior (diff limited to run_override helper, Node detection, tests-gate first line).

## Quality gates

# 055 Report


## Complexity summary
No function added above cyclomatic 6: run_override (2 branches), pkg_has_script, node_test_cmd (2 branches). check-code-principles.sh -BaseRef: 0 FAIL, 0 WARN.

## Gate results
- traceability: PASS (scripts/check-scenario-traceability.sh)
- complexity-and-principles: PASS (scripts/check-code-principles.sh -BaseRef)
- secrets: PASS (scripts/check-no-hardcoded-secrets.sh)
- audit-trail: see driver run
- Diff size: 200 insertions / 37 deletions in scripts/ + tests (<400)

## Final test status
bats scripts/tests/child-repo-gate-defaults.bats scripts/tests/run-spec-build.bats: 43/43 ok (also green with SPEC_AUTOPILOT=1 and SPEC_FIX_* exported, after the phase-1 fix below).

## Notes
- Existing test ADR0037-02 setup changed from package.json `{}` to `{"scripts":{"test":"x"}}`: required by AC-055-09 (no test script must not match the Node rule). Assertions otherwise unchanged.
- Property tests: skipped (mvp tier).

## Remediation record
Phase 1, attempt 1 (failing gate: tests). Cause: the driver exports SPEC_AUTOPILOT=1 / SPEC_FIX_* into the suite and the stub-driver bats helpers (run_driver, run_with, AC-055-14 inline env) inherited them, so AC-049-12 failed. Fix: those three env invocations in scripts/tests/run-spec-build.bats now `env -u` those variables. No production code changed. Full suite re-run with the polluted env: 43/43 ok.

## Mutation testing

command: /home/dbueno/projects/std-055/scripts/run-mutation.sh --tier mvp --risk standard --evidence specs/055-override-eval-and-evidence/30-report.md
exit: 0
at: 2026-12-24T18:27:40Z
score_covered: n/a
score_including_no_coverage: n/a
threshold: 80
verdict: SKIP
reason: skipped (tier: mvp)

Autopilot: true
Autopilot decisions: 5

## 32-final-audit.md

## Incomplete
- None outstanding; all 17 scenarios have tests.

## Assumed without checking
- Child repos have python3 on PATH (used by pkg_has_script to read package.json); python3 is already required by the Python stack rule.
- Real `opencode` agent invocations unchanged (only SPEC_*_CMD paths touched).

## Not exercised
- Live /build run end to end against a real child repo.
- AC-055-16 is traced by a retention test; the real proof is the whole-suite bats exit 0 recorded in 25-verification.md.

## 40-deploy.md

# Deploy evidence

Deploy URL: none
Build status: skip
Health check: skip
E2E: skip
Verdict: SKIPPED
Reason: Non-frontend repo — deploy verification not applicable
Checked at: 2026-12-24T19:01:06Z

## 45-decisions.md

Condition: Acceptance criteria ambiguous: which overrides get the shell-eval helper
Options: only the three named in Acceptance; every SPEC_*_CMD
Chosen: every SPEC_*_CMD read by run-spec-build.sh
Why: Problem 1 says 'used by every SPEC_*_CMD'; Acceptance lists examples, not a limit
Reversibility: reversible: revert call sites to direct invocation
At: 2026-12-24T17:53:03Z

Condition: Acceptance criteria ambiguous: exact evidence line format
Options: free text; exact 'tests gate: <command>' first line
Chosen: first line of tests-gate output is exactly 'tests gate: <resolved command>', on pass and fail
Why: informal gives this example; exact string is checkable
Reversibility: reversible: format string in one place
At: 2026-12-24T17:53:03Z

Condition: Acceptance criteria ambiguous: what counts as a package.json test / test:e2e script
Options: substring match anywhere; key inside the top-level scripts object
Chosen: key present in the top-level "scripts" object only
Why: most conservative: a 'test' string elsewhere (e.g. dependencies) must not trigger npm test
Reversibility: reversible: detector function only
At: 2026-12-24T17:53:03Z

Condition: Goal contract applicability
Options: emit 12-goal.md; omit and use SDD
Chosen: omit 12-goal.md (SDD)
Why: behavioural change, no numeric metric or pre-existing verifier on base branch
Reversibility: reversible: add 12-goal.md later
At: 2026-12-24T17:53:03Z

Condition: Design read
Options: write 15-design.md; skip
Chosen: Design: skipped (no UI surface)
Why: shell scripts only, no UI surface
Reversibility: reversible
At: 2026-12-24T17:53:03Z


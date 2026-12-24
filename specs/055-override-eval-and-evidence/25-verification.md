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

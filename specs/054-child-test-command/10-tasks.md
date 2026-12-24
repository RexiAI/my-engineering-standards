# 054 — Tasks

Design: skipped (no UI surface)

Goal contract: omitted — no yes/no verifier command already exists on the base branch (`docs/spec-pipeline/goal-contract.md` §Verification).

## Task 1 — Resolve the test command in one function (`resolve_test_cmd`)

Acceptance scenarios: `20-acceptance/AC-054-resolve-test-cmd.md` (AC-054-01..16).

- `scripts/run-spec-build.sh` defines a function named `resolve_test_cmd` that resolves the test command for the current working directory (the repo root) purely: it reads files in cwd plus `SPEC_TEST_CMD`, writes the resolved command string to stdout, writes errors to stderr, and has no other side effects.
- When `SPEC_TEST_CMD` is set to a non-empty value, `resolve_test_cmd` prints that value verbatim to stdout and returns 0 without consulting any repo marker file.
- When `SPEC_TEST_CMD` is unset or empty, `resolve_test_cmd` checks the cwd markers below in this exact order and returns the first match, printing the exact command string shown:
  1. directory `scripts/tests` exists AND `bats` is executable on PATH → `bats scripts/tests`
  2. `package.json` exists and defines a top-level `scripts.test` entry → `npm test`; when it also defines a top-level `scripts["test:e2e"]` entry → `npm test && npm run test:e2e`
  3. `pom.xml` exists → `mvn -q test`; else `build.gradle` or `build.gradle.kts` exists → `./gradlew test`
  4. `go.mod` exists → `go test ./...`
  5. `pyproject.toml` or `pytest.ini` exists → `pytest`
  6. `Cargo.toml` exists → `cargo test`
- A `scripts/tests` directory without `bats` on PATH does NOT match rule 1 and falls through to the next matching rule.
- A `package.json` without a `scripts.test` entry does NOT resolve to `npm test` and falls through to the next matching rule.
- When no rule matches, `resolve_test_cmd` prints exactly `tests: no test command detected; set SPEC_TEST_CMD` to stderr and returns a non-zero status; it never prints `bats scripts/tests` and never returns 0.
- Every command returned by `resolve_test_cmd` matches the exact string in the rule table above (no extra flags, no `| tee`, no wrapper).
- `resolve_test_cmd` (and any helper it calls) has cyclomatic complexity ≤6, and `scripts/check-code-principles.sh` reports 0 FAIL for `scripts/run-spec-build.sh`.
- Bats fixtures under `scripts/tests/fixtures/` (committed, one subdirectory per case) cover every rule above, the `test:e2e` variant, a `package.json` without a `test` script, the `scripts/tests`-without-`bats` case, an empty repo, and first-match precedence (e.g. `pom.xml` + `go.mod` → `mvn -q test`; `package.json` + `go.mod` → `npm test`).
- The bats tests for AC-054-01..16 are named with the scenario IDs so `scripts/check-scenario-traceability.sh --spec 054-child-test-command` traces them.
- In this repository root (with `bats` on PATH), `resolve_test_cmd` resolves to `bats scripts/tests`.

## Task 2 — Execute every `SPEC_*_CMD` override through `bash -c`

Acceptance scenarios: `20-acceptance/AC-054-shell-evaluated-overrides.md` (AC-054-17..20).

- Every override variable read in `scripts/run-spec-build.sh` is executed as a shell command string via `bash -c` (exit status of `bash -c` preserved): `SPEC_JUDGMENT_CMD`, `SPEC_SPECIFIER_CMD`, `SPEC_BUILDER_CMD`, `SPEC_TEST_CMD`, `SPEC_TRACEABILITY_CMD`, `SPEC_PRINCIPLES_CMD`, `SPEC_SECRETS_CMD`, `SPEC_AUDIT_CMD`, `SPEC_GOAL_CONTRACT_CMD`, `SPEC_RISK_CMD`, `SPEC_MUTATION_CMD`, `SPEC_PR_CMD`, `SPEC_CI_CHECK_CMD`, `SPEC_DEPLOY_CMD`.
- No override is expanded into positional arguments as an unquoted word-split command (no remaining `$cmd args`-style direct invocation for any of those variables).
- When an override value is unset/empty, the existing default command for that step is unchanged.
- Driver-supplied arguments (e.g. the spec slug passed to the specifier/builder/audit/goal-contract/PR steps) are appended to the override command string shell-quoted, so a bare executable path override still receives them as positional arguments.
- `SPEC_TEST_CMD='true && false'` makes the `tests` gate fail; `SPEC_TEST_CMD='true && true'` makes it pass; pipelines and quoted arguments behave as written by `bash -c`.
- Every override invocation path is covered by a bats check that reads `scripts/run-spec-build.sh` and asserts no direct unquoted `$var` execution remains for the listed variables, plus functional checks with `&&` overrides on at least one non-test gate.
- Existing stubs in `scripts/tests/run-spec-build.bats` still pass with the overrides supplied as bare executable paths, and the full `bats scripts/tests` suite is green.

## Task 3 — Wire `resolve_test_cmd` into the `tests` gate and record the resolved command

Acceptance scenarios: `20-acceptance/AC-054-tests-gate-wiring.md` (AC-054-21..23).

- The `tests` case of `run_one_local_gate` resolves its command through `resolve_test_cmd` on every gate invocation instead of the hardcoded `bats scripts/tests` default.
- When resolution fails (no marker and no override), the `tests` gate returns non-zero and the gate output file contains the exact line `tests: no test command detected; set SPEC_TEST_CMD`; no test command is run and the gate never passes silently or falls back to `bats`.
- When resolution succeeds, the gate output file contains a line `tests: command: <resolved command>` naming the exact resolved command string, followed by the command's combined stdout/stderr; the command is run through `bash -c` with its exit status preserved.
- When the `tests` gate fails, the failing-gate evidence passed back to the builder (`SPEC_FIX_EVIDENCE` / `FAILED_EVIDENCE`) contains the gate id `tests` and the same `tests: command: <resolved command>` line, so the `30-report.md` gate evidence names the resolved test command for a reviewer.
- The passing-run gate output file also contains the `tests: command: <resolved command>` line.

## Task 4 — Document the tests gate and replace the retired default

Acceptance scenarios: `20-acceptance/AC-054-docs.md` (AC-054-24..26).

- `docs/spec-pipeline/builder.md` documents the `tests` gate: the six ordered detection rules, the exact no-detection failure message `tests: no test command detected; set SPEC_TEST_CMD`, the `SPEC_TEST_CMD` override, and that every `SPEC_*_CMD` override is executed with `bash -c`.
- `commands/build.md` `# Gates` lists the `tests` gate id alongside the other gate ids, naming `scripts/run-spec-build.sh` and the `SPEC_TEST_CMD` override.
- `docs/changes/051-goal-driven-development.md` no longer quotes the retired default: the literal string `` `SPEC_TEST_CMD` (`bats scripts/tests`) `` (in its Gate Results `tests` heading) is replaced by wording naming the resolved test command.

## Open Questions

None.

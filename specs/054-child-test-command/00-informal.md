# 054 — `run-spec-build.sh` tests gate must run the child repo's own tests

## Problem (observed 2026-12-23/24 in child repo `cuadra-web`, Vite + React + TS)

1. **Wrong default command.** `scripts/run-spec-build.sh` `run_one_local_gate()` uses
   `local test_cmd="${SPEC_TEST_CMD:-bats scripts/tests}"`. In a child repo there is no
   `scripts/tests/` and usually no bats, so the `tests` gate fails every round regardless of the
   code. Spec 002 of cuadra-web burned the full Phase 1 budget (3/3) and stopped with
   `phase 1 budget exhausted (3/3): tests` while the builder's own run showed 37/37 unit and
   107/107 Playwright passing.
2. **Override is word-split, not shell-evaluated.** `$test_cmd >"$out_file"` is an unquoted
   expansion executed directly. `SPEC_TEST_CMD="npx vitest run && npx playwright test"` turns
   `&&`, `npx`, `playwright`, `test` into arguments of the first command, so the second suite
   never runs and the gate can report green without e2e. Same pattern affects every other
   `SPEC_*_CMD` override.

## What to do

- **Detection when `SPEC_TEST_CMD` is unset**, first match wins, in the repo root:
  1. `scripts/tests/` exists and `bats` on PATH → `bats scripts/tests` (this repo keeps today's behaviour).
  2. `package.json` with a `test` script → `npm test` (and, if a `test:e2e` script exists, `npm run test:e2e` after it; both must pass).
  3. `pom.xml` → `mvn -q test`; `build.gradle*` → `./gradlew test`.
  4. `go.mod` → `go test ./...`.
  5. `pyproject.toml`/`pytest.ini` → `pytest`.
  6. `Cargo.toml` → `cargo test`.
  7. Nothing detected → the gate FAILS with an explicit message `tests: no test command detected; set SPEC_TEST_CMD` (never a silent pass, never bats).
- **Shell evaluation of overrides**: every `SPEC_*_CMD` value is executed with `bash -c "$cmd"`
  (exit status preserved), so `&&`, pipes and quoting behave as written. Document it.
- **Record which command ran**: the gate output file and `30-report.md` evidence name the resolved
  test command, so a reviewer can see whether e2e actually ran.
- Put detection in one function (e.g. `resolve_test_cmd`), cyclomatic ≤6, reusable by `/build` docs.
- Update `docs/spec-pipeline/builder.md` (or wherever the gate table lives) and `docs/changes/051-…`
  references if they quote the old default.

## Acceptance (bats, fixtures under scripts/tests/fixtures)

- Fixture repos for each row of the detection table resolve to the expected command.
- Empty fixture → gate exit ≠ 0 with the explicit message.
- `SPEC_TEST_CMD='true && false'` → gate fails; `SPEC_TEST_CMD='true && true'` → gate passes
  (proves shell evaluation).
- This repo still resolves to `bats scripts/tests` (no regression in self-ci).

## Out of scope
Changing other gates' semantics beyond shell evaluation of their override.

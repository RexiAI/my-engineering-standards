# Tasks — 049 Harden `scripts/check-code-principles.sh` Gate

Design: skipped (no UI surface)

## 1. Promote SRP god-file and multi-language max file-size checks to `FAIL`

Update `scripts/check-code-principles.sh` and `scripts/gate-analysis-lib.sh` (`check_solid_srp`) so god files and oversized source/stylesheet files fail the gate by default.

- Discover `*.css` files under `SOURCE_DIR` honoring `FIND_PRUNE`, and include `CSS_FILES` in the zero-file discovery guard so a CSS-only directory is analyzed rather than skipped as empty.
- In `check_solid_srp`, lower the god-file line threshold from `>400` (and TSX/JSX `>300`) to `>150` lines while keeping `>15` methods (and TSX/JSX `>8` components), and emit `FAIL` (exit 1) by default without requiring `STRICT_GOD_FILE=1`.
- Enforce the max file-size `FAIL` check across Java (`*.java`), JS/TS (`*.ts`, `*.tsx`, `*.js`, `*.jsx`), Python (`*.py`) at `>150` lines, and CSS (`*.css`) at `>200` lines; Python `>150` lines emits `FAIL` directly while Python complexity/comments remain governed by `WARN_ONLY_LANGS`.
- Files at or below the threshold (`≤150` lines and `≤15` methods for code; `≤200` lines for CSS) do not trigger a god-file or max-file-size finding.
- Unrelated SOLID sub-checks (`OCP`, `ISP`, `DIP`) remain `WARN` under the default blocking set.

Acceptance scenarios: `20-acceptance/AC-051-01-srp-god-file-and-max-size.md`

## 2. Promote LSP excessive `instanceof` chains to `FAIL`

Update `scripts/gate-analysis-lib.sh` (`check_solid_lsp`) so excessive `instanceof` chains fail the gate.

- In `check_solid_lsp`, emit `FAIL` (exit 1) when a single Java (or JS/TS) file contains `≥3` `instanceof` occurrences.
- A file with `2` or fewer `instanceof` occurrences does not trigger an LSP finding.
- Python `isinstance` checks remain `WARN` (ADR 0006 D6 warn phase).

Acceptance scenarios: `20-acceptance/AC-051-02-lsp-instanceof-chains.md`

## 3. Promote KISS method length and parameter count to `FAIL`

Update `scripts/check-code-principles.sh` (`report_complexity_finding`) so `KISS_LINES` and `KISS_PARAMS` fail the gate for blocking languages.

- Route `KISS_LINES` (`Method body >20 lines`) through `classify "complexity" "fail" ...` instead of `"warn"`, so non-warn-only languages emit `FAIL` (exit 1).
- Route `KISS_PARAMS` (`Method with >6 parameters`) through `classify "complexity" "fail" ...` instead of `"warn"`, so non-warn-only languages emit `FAIL` (exit 1).
- Methods with `≤20` lines and `≤6` parameters do not trigger `KISS_LINES` or `KISS_PARAMS`.
- Python and Rust KISS findings remain `WARN` via `WARN_ONLY_LANGS` (ADR 0006 D6 warn phase), and `-BaseRef` blame scoping still demotes pre-existing untouched-hunk violations to `WARN`.

Acceptance scenarios: `20-acceptance/AC-051-03-kiss-lines-and-params.md`

## 4. Promote Naming `>3` parameters check to `FAIL`

Update `scripts/gate-clean-code-lib.sh` (`run_naming_gate`) so functions/methods with more than three parameters fail the gate.

- When the naming analyzer reports `"more than three parameters"` (`≥4` parameters), emit `FAIL` (exit 1) for non-warn-only languages (Java, Go, JS/TS).
- Functions/methods with `≤3` parameters do not trigger the finding.
- The other four naming heuristics (`single-character identifier`, `noise word in type name`, `encoded identifier`, `boolean flag parameter`) remain `WARN` in every mode (including `--blocking naming` and `STRICT_CLEAN_CODE=1`).
- Shell files (`*.sh`) remain excluded from the `naming` gate.

Acceptance scenarios: `20-acceptance/AC-051-04-naming-param-count.md`

## 5. Fix Java `record` false positive in YAGNI and preserve single-implementation interface as `WARN`

Update `scripts/gate-analysis-lib.sh` (`check_yagni`) to eliminate the Java `record` false positive while keeping single-implementation interface findings as `WARN`.

- Exclude Java `record` declaration lines (e.g., `record Foo(...) {}`, `public record Foo(...) { }`, compact or empty-body records) from the `Empty method body (java)` check.
- Genuine empty method bodies (e.g., `public void nothing() { }`) continue to emit `Empty method body (java)` as `WARN`.
- Keep `YAGNI: interface <Name> has exactly one implementation` at `WARN` (exit 0) under the default blocking set, including hexagonal port interfaces such as `ErpPort` with a single adapter.

Acceptance scenarios: `20-acceptance/AC-051-05-yagni-record-and-single-impl.md`

## 6. Fix DRY false positive on pure import blocks

Update `scripts/gate-analysis-lib.sh` (`check_dry`) so consecutive `import` statements are not reported as structural duplication.

- Ignore pure import blocks (4 or more consecutive `import ...;` lines) when building or emitting 4-line duplicate windows in `check_dry`.
- Genuine 4-line duplicate code blocks across two or more files continue to emit `Possible duplication` as `WARN`.

Acceptance scenarios: `20-acceptance/AC-051-06-dry-import-blocks.md`

## 7. Update test suites, script docs, and verify Self CI

Update the test suites and header documentation in `my-engineering-standards` to cover every promoted `FAIL` check and false-positive exemption, and verify all Self CI checks pass.

- Update `scripts/check-code-principles.selftest.sh`, `scripts/tests/check-code-principles.bats`, `scripts/tests/check-code-principles-clean-code.bats`, `scripts/tests/check-code-principles-blame.sh`, and any other affected contract tests to assert the promoted `FAIL` severities, boundary controls, Java `record` exemption, DRY import-block exemption, and YAGNI single-implementation `WARN` behavior.
- Trace every `AC-051-NN` scenario ID in `specs/051-harden-code-principles-gate/20-acceptance/` to an automated test.
- Update the header comments in `scripts/check-code-principles.sh` to accurately reflect the promoted severities and `*.css` scanning while keeping the complexity threshold at `> 6` with no threshold-override flag.
- Confirm `bash -n scripts/*.sh`, `make validate-all`, `make test-scripts`, `bash scripts/check-code-principles.selftest.sh`, `bash scripts/tests/check-code-principles-blame.sh`, `bash scripts/check-gate-consistency.sh`, `bash scripts/check-bats-assertions.sh`, and `bash scripts/check-scenario-traceability.sh --spec 051-harden-code-principles-gate` all exit `0`.

Acceptance scenarios: `20-acceptance/AC-051-07-tests-and-ci.md`

## Open Questions

None.

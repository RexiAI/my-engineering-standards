# 051 — Harden `scripts/check-code-principles.sh` Gate

## Problem

`scripts/check-code-principles.sh` currently emits `WARN` for several structural and style bloat checks (god files, excessive `instanceof` chains, long method bodies, excessive parameter counts), allowing bloated code to pass the design-principles gate. At the same time, a few known false positives (Java `record` declarations flagged as empty method bodies, and consecutive `import` blocks flagged as duplication) undermine trust in strict `FAIL` enforcement.

## Goal

Harden `scripts/check-code-principles.sh` (and its helper libraries `scripts/gate-analysis-lib.sh` and `scripts/gate-clean-code-lib.sh`) so structural and style bloat fails the gate instead of passing as `WARN`, fix the known false positives so `FAIL` is strict and trustworthy, and update the test suite so `self-ci.yml` passes cleanly.

## Requirements

### 1. Promote checks from WARN to FAIL

Promote the following checks from `WARN` to `FAIL`:

- **SRP — god files and max file size**:
  - Flag god files (>150 lines or >15 methods) as `FAIL`.
  - Apply a max file-size check across Java, JS/TS, Python, and CSS: >150 lines for code files (Java, JS/TS, Python) and >200 lines for CSS files (`*.css`) emits `FAIL`.
- **LSP — excessive `instanceof` chains**:
  - Flag excessive `instanceof` chains in one file (≥3 in Java) as `FAIL`.
- **KISS — method/function length and parameter count**:
  - Flag method/function body >20 lines (`KISS_LINES`) as `FAIL`.
  - Flag method/function with >6 parameters (`KISS_PARAMS`) as `FAIL`.
- **Naming — parameter count**:
  - Flag functions/methods with >3 parameters as `FAIL`.

### 2. Fix known false positives

- **Java `record` declarations**: `record Foo(...) {}` declarations (including compact or empty-body records) must NOT trigger `Empty method body (java)`.
- **DRY import blocks**: `Possible duplication` must ignore pure import blocks (consecutive `import ...;` lines).
- **YAGNI single-implementation interface**: Keep `YAGNI: interface has one implementation` as `WARN` (or allow an explicit port/adapter exemption), because hexagonal ports such as `ErpPort` legitimately start with one adapter.

### 3. Tests and CI

- Update the script's unit and contract tests in `my-engineering-standards` (`scripts/check-code-principles.selftest.sh`, `scripts/tests/check-code-principles.bats`, `scripts/tests/check-code-principles-clean-code.bats`, `scripts/tests/check-code-principles-blame.sh`, and any affected contract tests) to cover every promoted `FAIL` rule and the Java `record` / import-block / YAGNI single-implementation exemptions.
- Ensure `.github/workflows/self-ci.yml` passes cleanly with all updated checks and tests.

## Out of scope

- No UI surface; no design read (`15-design.md`) is needed.
- Do not change unrelated gates or promote `YAGNI: interface has one implementation` to `FAIL`.

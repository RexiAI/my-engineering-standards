# Build Report — 051-harden-code-principles-gate

- Profile: `split` (`implements=2`, `risk=standard`, `reason=unknown-class`)
- Verifier strength: unverified
- Remediation record: none (no BLOCK occurred; no `25-verification.md` present yet in split mode)

## Summary of Changes

1. **Task 1 — SRP god-file & multi-language max file-size (`FAIL`)**:
   - Added `CSS_FILES` / `NONTEST_CSS` discovery under `FIND_PRUNE` in `scripts/check-code-principles.sh`, included `CSS_FILES` in the zero-file guard (appending `css` to the scanned extensions list) and `-BaseRef` diff inputs, and dispatched `check_solid_srp "$NONTEST_CSS" css`.
   - Added `emit_promoted_fail` in `scripts/check-code-principles.sh` so promoted checks emit `FAIL` by default while still honoring `-BaseRef` blame scoping.
   - Updated `check_solid_srp` in `scripts/gate-analysis-lib.sh` to enforce `>150` lines / `>15` methods (TSX/JSX `>150` lines / `>8` components) across Java, Go, JS/TS, and Python, and `>200` lines for CSS, emitting `FAIL` without requiring `STRICT_GOD_FILE=1`. OCP, ISP, and DIP remain `WARN`.
2. **Task 2 — LSP `instanceof` chains (`FAIL`)**:
   - Updated `check_solid_lsp` in `scripts/gate-analysis-lib.sh` to emit `FAIL` for `≥3` `instanceof` occurrences in Java / JS-TS while keeping Python `isinstance` at `WARN`.
3. **Task 3 — KISS method length & parameter count (`FAIL`)**:
   - Updated `report_complexity_finding` in `scripts/check-code-principles.sh` to route `KISS_LINES` (`>20` lines) and `KISS_PARAMS` (`>6` parameters) through `classify "complexity" "fail" ...`, preserving Python/Rust `WARN` via `WARN_ONLY_LANGS` and `-BaseRef` blame scoping.
4. **Task 4 — Naming `>3` parameters (`FAIL`)**:
   - Updated `run_naming_gate` in `scripts/gate-clean-code-lib.sh` to emit `FAIL` for `"more than three parameters"` on non-warn-only languages while keeping the other four naming heuristics at `WARN` and `*.sh` excluded.
   - Hardened `declshape()` in `scripts/gate-clean-code-lib.sh` to ignore qualified method/package calls (`pre ~ /\./`, e.g., `fmt.Fprintf(...)`).
5. **Task 5 — YAGNI Java `record` exemption & single-impl `WARN`**:
   - Updated `check_yagni` in `scripts/gate-analysis-lib.sh` to exclude Java `record` declarations from `Empty method body (java)` while keeping genuine empty method bodies and single-implementation interfaces at `WARN`.
6. **Task 6 — DRY pure import-block exemption**:
   - Updated `check_dry` in `scripts/gate-analysis-lib.sh` to skip `import` lines when building 4-line windows while keeping genuine 4-line code duplicates at `WARN`.
7. **Task 7 — Tests, docs, and Self CI verification**:
   - Added `scripts/tests/ac-051-harden-code-principles-gate.bats` covering `AC-051-01` through `AC-051-24`.
   - Updated `scripts/check-code-principles.selftest.sh`, `scripts/tests/check-code-principles.bats`, `scripts/tests/check-code-principles-clean-code.bats`, `scripts/tests/check-code-principles-blame.sh`, and header docs in `scripts/check-code-principles.sh`.

## Complexity Summary

- Shell functions added/modified: `emit_promoted_fail` (CC=4), `report_complexity_finding` (CC=5), `check_solid_srp` (refactored branches per language), `check_solid_lsp` (CC=5), `run_naming_gate` (CC=5).
- Self-check on diff (`scripts/check-code-principles.sh -BaseRef HEAD .`): `0 FAIL(s), 0 WARN(s)`.

## Gate Results

### `traceability` — `scripts/check-scenario-traceability.sh`
command: `bash scripts/check-scenario-traceability.sh --spec 051-harden-code-principles-gate`
exit: 0
at: 2026-12-17T09:58:46Z
result: PASS — 24 live scenarios (`AC-051-01`..`AC-051-24`) traced, 0 untraced.

### `complexity-and-principles` — `scripts/check-code-principles.sh`
command: `bash scripts/check-code-principles.sh -BaseRef HEAD .`
exit: 0
at: 2026-12-17T10:03:15Z
result: PASS — `0 FAIL(s), 0 WARN(s)`.

### `secrets` — `scripts/check-no-hardcoded-secrets.sh`
command: `bash scripts/check-no-hardcoded-secrets.sh`
exit: 0
at: 2026-12-17T09:58:46Z
result: PASS — no hardcoded credential values found.

### Additional Contract & Validation Gates
- `bash scripts/check-gate-consistency.sh` — exit 0 (`Gate consistency check: PASSED`, 9 gates) at `2026-12-17T09:58:46Z`
- `bash scripts/check-bats-assertions.sh` — exit 0 (`124 bats file(s), no vacuous assertions`) at `2026-12-17T09:58:46Z`
- `bash scripts/check-orchestration.sh` — exit 0 (`All orchestration references valid.`) at `2026-12-17T10:01:00Z`
- `make validate-all` — exit 0 (`All validations passed.`) at `2026-12-17T10:01:00Z`
- `for f in scripts/*.sh; do bash -n "$f"; done` — exit 0 (`SYNTAX_OK`) at `2026-12-17T10:01:00Z`

## Final Test Status

- `scripts/tests/ac-051-harden-code-principles-gate.bats`: **PASS** (24/24 tests, exit 0)
- `scripts/tests/check-code-principles.bats` + `scripts/tests/check-code-principles-clean-code.bats` + `scripts/tests/ac-051-harden-code-principles-gate.bats`: **PASS** (94/94 tests, exit 0, via `scripts/agent-test-summary.sh`)
- `scripts/check-code-principles.selftest.sh`: **PASS** (exit 0)
- `scripts/tests/check-code-principles-blame.sh`: **PASS** (exit 0)
- Full `make test-scripts` (`BATS_JOBS=4`): 119/124 bats files green; 5 failures in unrelated/uncommitted-tree checks (documented in `32-final-audit.md` and below).

## Final Audit Resolution (`32-final-audit.md`)

- **Incomplete**: None; all 7 tasks implemented and verified.
- **Assumed without checking**: All 3 initial assumptions were checked and resolved (`declshape()` qualified-call guard keeps `AC-032-12-03` green; traceability 24/24 green; bats-assertions 124/124 green).
- **Not exercised / Out-of-scope findings**:
  - `AC-047-41` (`scripts/check-stop-and-ask-matrix.sh`) fails `AC-009-03-03` only while `scripts/check-code-principles.sh` has an uncommitted working-tree diff (resolves once committed by PR Opener; `> 6` threshold and no override flag are intact).
  - Four pre-existing failures outside spec 049's scope (`scripts/tests/antigravity.bats` expecting 5 vs 7 self-test cases, `scripts/tests/ac-043-probes.bats` `AC-043-26`, `scripts/tests/autopilot-enforcement.bats` `AC-035-36`, `scripts/tests/record-gate-run.bats` empty-record stderr match) were left untouched per the Stop-and-Ask decision matrix; recommend a follow-up spec to reconcile them on `main`.

## Mutation testing

command: scripts/run-mutation.sh --tier mvp --evidence specs/051-harden-code-principles-gate/30-report.md
exit: 0
at: 2026-12-17T10:05:08Z
score_covered: n/a
score_including_no_coverage: n/a
threshold: 80
verdict: SKIP
reason: skipped (tier: mvp)

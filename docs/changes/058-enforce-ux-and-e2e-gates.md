# 058-enforce-ux-and-e2e-gates

> Spec pipeline archive. Original source: `specs/058-enforce-ux-and-e2e-gates/` (deleted by this script).
> Archived: 2026-12-26

## Original ask

# 058 — Enforce Laws of UX and Frontend E2E Gates

## Incident (2026-12-25 / 2026-12-26, cuadra-web PRs #8 and #9)
Across two consecutive frontend sessions in `cuadra-web`, UX-law defects reached
PRs while all local gates reported green:

1. `check-audit-trail.sh` silently passed a frontend spec when `15-design.md`
   was absent (and did not check that a present `15-design.md` contained a
   `## Design Laws` table).
2. `docs/spec-pipeline/builder.md` never instructed the builder to read
   `15-design.md` or verify its `Design Laws` / `Watch items` per task.
3. No static gate checked CSS/JSX for recurring Laws-of-UX regressions:
   - Fitts's Law: resetting `min-height: 0` inside `@media (min-width: ...)`
     without `(pointer: fine)` shrinks touch targets on touch tablets, and
     inline links inside banners dropped to 16px height on mobile.
   - Jakob's Law / semantics: `<footer>` link lists lacked `<nav aria-label>`.
   - Hick's / Miller's Law: single-screen `<form>` walls rendered 7+ controls
     at once without progressive disclosure.
4. Ad-hoc UI PRs (outside `/spec`) had no explicit rule in `AGENTS.md`
   requiring `test:e2e` and the Laws-of-UX core set before opening or pushing.

## What to change
1. **Frontend `15-design.md` enforcement in `scripts/check-audit-trail.sh`:**
   - In frontend repos (`frontend_repo`), require either a non-empty
     `15-design.md` with a `## Design Laws` table or an explicit
     `Design: skipped` line in `10-tasks.md`.
   - Extend `--selftest` and bats tests to cover missing `15-design.md` without
     skip line, explicit `Design: skipped`, and stub `15-design.md` missing
     `## Design Laws`.
2. **Mechanical UX hygiene gate (`scripts/check-ux-laws.sh`):**
   - Scan frontend `*.css` / `*.tsx` / `*.jsx` files (skipping tests/docs):
     - `FAIL` on `@media (min-width: ...)` blocks that reset `min-height: 0`
       without `(pointer: fine)` (Fitts's Law on touch tablets).
     - `WARN` on `<footer>` containing `<ul>` with links (`<a `) and no `<nav`
       landmark (Jakob's Law / accessibility).
     - `WARN` on `<form>` files declaring >5 form controls (`<input`, `<select`,
       `<textarea`) in one component without progressive disclosure (Hick's /
       Miller's Law).
   - Provide `--selftest` and wire into `scripts/run-spec-build.sh` local gates
     (`ux-laws`, overridable via `SPEC_UX_LAWS_CMD`).
3. **Pipeline & operator docs (`AGENTS.md`, `docs/spec-pipeline/builder.md`,
   `skills/design-read/SKILL.md`, `skills/design-read/references/ux.md`):**
   - `builder.md`: require reading `15-design.md` (when present) and verifying
     each `Design Laws` row and `Watch item` per task.
   - `AGENTS.md`: document `scripts/check-ux-laws.sh` and require running
     `test:e2e` (when `scripts."test:e2e"` exists) + applying the UX core set
     before opening/pushing any UI PR (including ad-hoc PRs outside `/spec`).
   - `design-read` skill + `ux.md`: require executable E2E/Playwright checks in
     `How a reviewer checks it` for Fitts's Law / layout when E2E tests exist.

## Tasks

# Tasks — 058-enforce-ux-and-e2e-gates

Design: skipped (no UI surface)

## Task 1 — Enforce frontend `15-design.md` and `## Design Laws` in `check-audit-trail.sh`
- Update `check_design_if_present` in `scripts/check-audit-trail.sh` so frontend repos require either a non-empty `15-design.md` containing `## Design Laws` or an explicit `Design: skipped` line in `10-tasks.md`.
- Keep non-frontend repos backward-compatible (missing `15-design.md` tolerated; present-but-empty fails).
- Extend `check-audit-trail.sh --selftest` and add bats tests (`AC-058-01-*`).

## Task 2 — Add `scripts/check-ux-laws.sh` gate and wire into `run-spec-build.sh`
- Create `scripts/check-ux-laws.sh` checking Fitts's Law (`min-height: 0` in `min-width` media query without `pointer: fine` → `FAIL`), Jakob's Law (`<footer>` link list without `<nav` → `WARN`), and Hick/Miller's Law (`<form>` with >5 input/select/textarea controls → `WARN`).
- Support `--selftest` and clean exit `0` when no frontend files exist.
- Wire `ux-laws` into `scripts/run-spec-build.sh` local gates (overridable via `SPEC_UX_LAWS_CMD`) and cover with bats tests (`AC-058-02-*`).

## Task 3 — Update `builder.md`, `AGENTS.md`, and `design-read` skill docs
- Update `docs/spec-pipeline/builder.md` so stage 2 explicitly reads `15-design.md` and verifies `Design Laws` and `Watch items` per task.
- Update `AGENTS.md` to document `scripts/check-ux-laws.sh` and mandate running `test:e2e` (when configured) and checking the Laws-of-UX core set on all UI PRs, including ad-hoc PRs outside `/spec`.
- Update `skills/design-read/SKILL.md` and `skills/design-read/references/ux.md` to require executable Playwright/E2E verification in `How a reviewer checks it` for Fitts's Law and responsive layout when the repo has E2E tests.
- Add bats verification tests (`AC-058-03-*`) and verify all standards self-checks pass.

## Acceptance scenarios

## AC-058-01 — Frontend spec without `15-design.md` and without `Design: skipped` fails
## AC-058-02 — Frontend spec with explicit `Design: skipped` passes
## AC-058-03 — Present `15-design.md` without `## Design Laws` fails
## AC-058-04 — CSS `min-height: 0` inside `@media (min-width: ...)` without `pointer: fine` fails
## AC-058-05 — CSS `min-height: 0` guarded by `pointer: fine` passes
## AC-058-06 — TSX footer without `<nav` and form with >5 controls emit WARN without failing
## AC-058-07 — `run-spec-build.sh` runs the `ux-laws` local gate
## AC-058-08 — `builder.md` requires reading `15-design.md` and checking Design Laws
## AC-058-09 — `AGENTS.md` documents `check-ux-laws.sh` and mandates E2E + UX core set on UI PRs
## AC-058-10 — `design-read` skill requires executable E2E checks for Fitts's Law when Playwright/E2E exists

## Verification

# Verification Report — 058-enforce-ux-and-e2e-gates

Verdict: PASS

## No unaccounted behavior
Reviewed `git diff origin/main` and untracked files: every edit maps directly to `specs/058-enforce-ux-and-e2e-gates/10-tasks.md` (`check-audit-trail.sh`, `check-ux-laws.sh`, `run-spec-build.sh`, `builder.md`, `AGENTS.md`, `skills/design-read/`, and `ac-058-enforce-ux-and-e2e-gates.bats`). No gate thresholds weakened.

## Evidence: scenario traceability

command: scripts/check-scenario-traceability.sh --spec 058-enforce-ux-and-e2e-gates
exit: 0
at: 2026-12-26T10:29:15Z

Scenario IDs found: 10 live, 844 archived
PASS AC-058-01 — traced to a test
PASS AC-058-02 — traced to a test
PASS AC-058-03 — traced to a test
PASS AC-058-04 — traced to a test
PASS AC-058-05 — traced to a test
PASS AC-058-06 — traced to a test
PASS AC-058-07 — traced to a test
PASS AC-058-08 — traced to a test
PASS AC-058-09 — traced to a test
PASS AC-058-10 — traced to a test
✔ Scenario traceability check: every scenario traced, every reference resolves.

## Evidence: full test suite

command: bats scripts/tests/ac-058-enforce-ux-and-e2e-gates.bats scripts/tests/check-audit-trail.bats scripts/tests/run-spec-build.bats scripts/tests/ac-047-design-skill.bats
exit: 0
at: 2026-12-26T10:29:16Z

43 tests, 0 failures

## Evidence: complexity gate

command: scripts/check-code-principles.sh -BaseRef origin/main
exit: 0
at: 2026-12-26T10:29:28Z

✔ Design-principles check: 0 FAIL(s), 0 WARN(s).

## Evidence: design-principles gate

command: scripts/check-code-principles.sh -BaseRef origin/main
exit: 0
at: 2026-12-26T10:29:28Z

✔ Design-principles check: 0 FAIL(s), 0 WARN(s).

## Evidence: scenario-to-behavior spot check

command: scripts/check-audit-trail.sh --selftest && scripts/check-ux-laws.sh --selftest
exit: 0
at: 2026-12-26T10:29:20Z

✔ Selftest: every audit-trail scenario exercised and passing.
✔ UX-laws selftest passed.

## Quality gates

# Build Report — 058-enforce-ux-and-e2e-gates

Branch: `spec/058-enforce-ux-and-e2e-gates`
Conformance tier: `mvp`

## Summary
Implemented all 3 tasks in `specs/058-enforce-ux-and-e2e-gates/10-tasks.md`:
1. `scripts/check-audit-trail.sh` now requires frontend repos to provide either a non-empty `15-design.md` with `## Design Laws` or an explicit `Design: skipped` line in `10-tasks.md`.
2. Added `scripts/check-ux-laws.sh` (Fitts's Law CSS check, Jakob's Law footer landmark check, Hick/Miller form control count check, `--selftest`) and wired `ux-laws` into `scripts/run-spec-build.sh`.
3. Updated `docs/spec-pipeline/builder.md`, `AGENTS.md`, `skills/design-read/SKILL.md`, and `skills/design-read/references/ux.md`, and added `scripts/tests/ac-058-enforce-ux-and-e2e-gates.bats` covering `AC-058-01`..`AC-058-10`.

## Gate Results
- `bats` (4 suites, 43 tests): PASS (`exit 0`)
- `scripts/check-audit-trail.sh --selftest`: PASS (`exit 0`)
- `scripts/check-ux-laws.sh --selftest`: PASS (`exit 0`)
- `scripts/check-skills.sh`: PASS (`exit 0`)
- `scripts/check-orchestration.sh`: PASS (`exit 0`)
- `scripts/check-doc-section-refs.sh`: PASS (`exit 0`)
- `scripts/check-agent-line-cap.sh`: PASS (`exit 0`)
- `scripts/check-scenario-traceability.sh --spec 058-enforce-ux-and-e2e-gates`: PASS (`10/10`)
- `scripts/check-code-principles.sh -BaseRef origin/main`: PASS (`0 FAILs, 0 WARNs`)

## Mutation testing
Skipped (`mvp` tier; bash scripts + markdown documentation only).

## 32-final-audit.md

# Final Audit — 058-enforce-ux-and-e2e-gates

## Incomplete
- None.

## Assumed without checking
- Full repository `bats scripts/tests` suite (all unrelated specs) will be exercised by GitHub Actions `self-ci` on the opened PR; all affected suites (`ac-058`, `check-audit-trail`, `run-spec-build`, `ac-047-design-skill`) and all structural scripts passed locally.

## Not exercised
- Mutation testing skipped (bash scripts + markdown docs, `mvp` tier).

## 40-deploy.md

# Deploy evidence

Deploy URL: none
Build status: skip
Health check: skip
E2E: skip
Verdict: SKIPPED
Reason: Non-frontend repo — deploy verification not applicable
Checked at: 2026-12-26T11:22:07Z

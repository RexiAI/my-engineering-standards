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

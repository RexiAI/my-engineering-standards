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

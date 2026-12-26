# Acceptance Criteria — Task 2: `scripts/check-ux-laws.sh` gate

## AC-058-04 — CSS `min-height: 0` inside `@media (min-width: ...)` without `pointer: fine` fails
Given a CSS file with `@media (min-width: 768px) { .site-footer a { min-height: 0; } }`
When `scripts/check-ux-laws.sh` scans the directory
Then it reports a Fitts's Law FAIL and exits 1.

## AC-058-05 — CSS `min-height: 0` guarded by `pointer: fine` passes
Given a CSS file with `@media (hover: hover) and (pointer: fine) and (min-width: 768px) { .site-footer a { min-height: 0; } }`
When `scripts/check-ux-laws.sh` scans the directory
Then it exits 0 with 0 FAILs.

## AC-058-06 — TSX footer without `<nav` and form with >5 controls emit WARN without failing
Given TSX files containing a `<footer>` with `<ul>` links without `<nav` and a `<form>` with 7 inputs
When `scripts/check-ux-laws.sh` scans the directory
Then it emits WARN lines for Jakob's Law and Hick/Miller's Law and exits 0.

## AC-058-07 — `run-spec-build.sh` runs the `ux-laws` local gate
Given a spec build run via `scripts/run-spec-build.sh`
When `SPEC_UX_LAWS_CMD` is configured to fail
Then Phase 1 records `ux-laws` as a failing local gate.

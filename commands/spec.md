---
description: Run the Specifier stage of the spec pipeline on an informal spec, then stop for human review.
---

Run stage 1 of the spec pipeline (`docs/SPEC_PIPELINE.md`) for: $ARGUMENTS

1. Run `scripts/judgment-preflight.sh` (fail-open unless `JUDGMENT_REQUIRED=1` or `--require-judgment`).
2. Run `scripts/autopilot-trigger.sh $ARGUMENTS`. When it prints `autopilot`, remove the
   literal token from `$ARGUMENTS` and enable autopilot (`docs/SPEC_PIPELINE.md §Autopilot mode`).
   When it prints `normal`, behavior is unchanged and the human review gate stays.
   Detection is delegated to the script; do not re-implement the token match here.
3. If `$ARGUMENTS` looks like an existing `specs/NNN-slug/00-informal.md` path (or
   `NNN-slug` whose `specs/NNN-slug/00-informal.md` exists), use it directly. Otherwise
   treat `$ARGUMENTS` as the informal spec content itself: pick the next sequence number,
   choose a short slug from the content, create `specs/NNN-slug/00-informal.md` with that
   content verbatim, then proceed.
4. Invoke `spec-specifier` directly. The specifier loads `skills/design-read/SKILL.md`
   only when the informal spec names a UI surface and writes `15-design.md`; otherwise it
   records `Design: skipped (no UI surface)` in `10-tasks.md`.
5. When `spec-specifier` finishes, print the paths to `10-tasks.md`, `20-acceptance/`,
   `12-goal.md` (if created), `15-design.md` (if created), and any open questions it raised.
   - In `normal` mode, **stop** — do not run `/build` automatically. The human reviews
     these files before continuing.
   - In `autopilot` mode, continue directly and hand stages 2–5d to the driver: run
     `scripts/run-spec-build.sh --autopilot <NNN-slug>` and do not run those stages inline.
     When it finishes and `docs/changes/<NNN-slug>.md` does not exist, the last line you
     print must name `scripts/run-spec-build.sh --resume <NNN-slug>`.

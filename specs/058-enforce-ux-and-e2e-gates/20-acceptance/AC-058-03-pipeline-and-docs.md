# Acceptance Criteria — Task 3: Pipeline docs and UX skill updates

## AC-058-08 — `builder.md` requires reading `15-design.md` and checking Design Laws
Given `docs/spec-pipeline/builder.md`
When inspected for stage-2 sequence instructions
Then it explicitly instructs the builder to read `15-design.md` (when present) and verify `Design Laws` and `Watch items`.

## AC-058-09 — `AGENTS.md` documents `check-ux-laws.sh` and mandates E2E + UX core set on UI PRs
Given `AGENTS.md`
When inspected for General Rules
Then it references `scripts/check-ux-laws.sh` and requires running `test:e2e` (when configured) and applying `skills/design-read/references/ux.md` on UI PRs including ad-hoc PRs outside `/spec`.

## AC-058-10 — `design-read` skill requires executable E2E checks for Fitts's Law when Playwright/E2E exists
Given `skills/design-read/SKILL.md` and `skills/design-read/references/ux.md`
When inspected for verification rules
Then they require executable E2E/Playwright assertions (not static CSS inspection alone) for Fitts's Law touch targets when the repo has E2E tests.

---
description: Delegate E2E journey authoring, maintenance, or bounded bug-bash runs to the e2e-runner subagent.
---

Delegate the requested E2E task to the `e2e-runner` subagent: $ARGUMENTS

1. Pass `$ARGUMENTS` to the `e2e-runner` subagent, covering either of its two duties:
   - **Author/maintain** agentic E2E journeys under `tests/**` (and `e2e.config.ts` when requested).
   - **Bounded bug-bash** runs against a target flow, promoting only confirmed `ASSERTION_FAILED` repros.
2. Preserve `e2e-runner`'s contract defined in `agents/e2e-runner.md`:
   - Edits stay strictly within `tests/**` and `e2e.config.ts`.
   - Ground truth comes from run artifacts (`.e2e/report.json` and `.e2e/failures/`), never exit codes alone.
   - No commit, no push, no branch, no tag.
3. Return the subagent's structured summary verbatim.

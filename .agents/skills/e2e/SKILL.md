---
name: e2e
description: Delegate E2E journey authoring, maintenance, or bounded bug-bash runs to the e2e-runner subagent. Trigger with /e2e.
license: See repo root
---

# E2E Runner (`/e2e`)

Thin Antigravity slash-command pointer to `commands/e2e.md` and the `e2e-runner` subagent (`agents/e2e-runner.md`).

## When to use

- User invokes `/e2e <request>` to author or maintain agentic E2E journeys (`tests/**/*.e2e.ts`, `e2e.config.ts`).
- User invokes `/e2e bug-bash <flow>` for a bounded bug-bash run against a target flow.

## Procedure

1. Read `commands/e2e.md` for the canonical invocation contract.
2. Call `invoke_subagent` with:
   - `TypeName`: `"e2e-runner"`
   - `Role`: `"E2E Runner"`
   - `Prompt`: Pass the user's request verbatim, specifying whether the duty is journey authoring/maintenance or a bounded bug-bash run.
3. Wait for the subagent notification and return its structured summary verbatim.

## Scope boundaries

- Edits stay strictly within `tests/**` and `e2e.config.ts` (enforced by `agents/e2e-runner.md`).
- Ground truth comes from run artifacts (`.e2e/report.json` and `.e2e/failures/`), never exit codes alone.
- No commit, no push, no branch, no tag.

## Validation

- Structural validation is covered by `scripts/check-antigravity.sh` and `scripts/tests/ac-052-e2e-review-commands.bats`.

---
name: autopilot
description: Run one or more specs end-to-end in unattended autopilot mode — no human review gate, every ask resolved via documented defaults and logged in 45-decisions.md. Trigger with /autopilot <slug> [<slug> ...].
license: See repo root
---

# Spec Pipeline — Queue Autopilot (`/autopilot`)

Runs one or more specification slugs end-to-end through the two-agent pipeline (`spec-specifier`, `spec-builder`, and deterministic scripts) with autopilot explicitly enabled (`docs/SPEC_PIPELINE.md §Autopilot mode`), recording every resolved ask in `specs/<slug>/45-decisions.md` and emitting a deterministic morning report.

## When to use

- User invokes `/autopilot <slug> [<slug> ...]`.
- User asks to process a queue of prepared `specs/NNN-slug/00-informal.md` specs unattended.

## Invocation

- `/autopilot 001-discount-system`
- `/autopilot 001-discount-system 002-order-outbox`

## Procedure

Read `docs/SPEC_PIPELINE.md` (`§Autopilot mode`, `§Hard stops`, `§Never-list`, `§Recording decisions`) before starting.

1. **Require explicit slug arguments**:
   If the user provided no `<slug>` arguments, print exactly:
   ```text
   usage: /autopilot <slug> [<slug> ...]
   ```
   and stop immediately. Never guess or infer slugs from the working tree.
2. **Enable autopilot invariants**:
   - Autopilot is unconditionally `on` (`SPEC_AUTOPILOT=1`) for every stage in the queue.
   - Never call `ask_question`, never pause at the Stage-1 human review gate, and never wait for user input.
   - Resolve every ask condition using the `## Autopilot mode` disposition table in `docs/SPEC_PIPELINE.md` and record each decision via `scripts/autopilot-decisions.sh`.
3. **Process each `<slug>` sequentially in queue order**:
   For each `<slug>`:
   - **Preflight**: Run `scripts/autopilot-preflight.sh <slug>` via `run_command`. On non-zero exit, treat it as a hard stop (do not skip to the next slug).
   - **Stage 1 (if needed)**: If `specs/<slug>/10-tasks.md` or `specs/<slug>/20-acceptance/` is absent, invoke `spec-specifier` via `invoke_subagent` with autopilot `on`; the specifier loads the design skill only for a UI surface.
   - **Build, gates, PR, CI, deploy, archive**: Delegate build execution to `scripts/run-spec-build.sh --autopilot <slug>` (with `spec-builder` as the sole build agent and `scripts/open-spec-pr.sh` owning commits, push, draft PR, and stage-5d archival).
   - **Hard-stop handling**: On any hard stop (`docs/SPEC_PIPELINE.md §Hard stops` or `§Never-list`), halt the queue immediately at the first hard stop — **do not** continue to the next slug.
   - **Harness problems**: On an environment or tool problem (missing file, broken credential), run `scripts/record-harness-issue.sh specs/<slug> --kind <environment|task|tool> --task <label> --detail <text>`, then continue or stop per the matrix. A harness issue is not a gate failure and never a pass.
4. **Write the morning report (always, even on hard stop)**:
   Run `scripts/autopilot-report.sh` with the queue outcomes so `docs/changes/autopilot-YYYY-MM-DD.md` (when at least one PR opened) or `specs/autopilot-YYYY-MM-DD.md` (when none opened) is written deterministically. Report the generated morning report path and opened draft PR URLs.

## What it is not

- Not an override for hard stops or the never-list: no merges, no git tags, no push to `main`/`master`, no force-push, no branch deletion, and no gate-threshold edits.

## Validation

- Level 1 structural validation covered by `scripts/check-antigravity.sh` and `scripts/tests/antigravity.bats`.

## Margin notes

- Stop the entire queue at the first hard stop so dependent specs never build on broken or dirty state.

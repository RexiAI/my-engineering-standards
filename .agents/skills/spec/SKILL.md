---
name: spec
description: Run Stage 1 (Specifier) and Stage 1.5 (UX Designer) of the spec pipeline on an informal spec, then stop at the human review gate. Trigger with /spec, "run the specifier", or "formalize informal spec".
license: See repo root
---

# Spec Pipeline — Stage 1 (`/spec`)

Formalizes an informal specification (`specs/NNN-slug/00-informal.md`) into numbered tasks (`10-tasks.md`), Given/When/Then acceptance scenarios (`20-acceptance/AC-NNN-*.md`), and—when a frontend surface exists—a design specification (`15-design.md`), then stops for human review.

## When to use

- User invokes `/spec <slug, path, or informal spec text>`.
- User asks to formalize a new feature or spec into tasks and acceptance scenarios before building.

## Invocation

- `/spec specs/001-discount-system/00-informal.md`
- `/spec 001-discount-system`
- `/spec Add retry-safe idempotency keys to POST /orders`
- `/spec 001-discount-system autopilot` (runs Stage 1 and continues directly through `/build` in autopilot mode)

## Procedure

Read `docs/SPEC_PIPELINE.md` (`§Stages`, `§Artifact layout`, `§Stop-and-Ask decision matrix`, `§Autopilot mode`) before delegating. You are the pipeline coordinator; do not write `10-tasks.md`, `20-acceptance/`, or `15-design.md` yourself.

1. **Judgment preflight (fail-open unless required)**:
   Run `scripts/judgment-preflight.sh` via `run_command`. Exit `0` (healthy or unconfigured warning) proceeds; only a non-zero exit (when `JUDGMENT_REQUIRED=1` or `--require-judgment` is active) halts the run.
2. **Autopilot detection**:
   Run `scripts/autopilot-trigger.sh <user-arguments>` via `run_command`.
   - If it prints `autopilot`, strip the `autopilot` token from the arguments and enable autopilot rules (`docs/SPEC_PIPELINE.md §Autopilot mode`).
   - If it prints `normal`, keep the human review gate active.
   Do not re-implement token detection inline.
3. **Resolve or create `00-informal.md`**:
   - If the remaining argument points to an existing `specs/NNN-slug/00-informal.md` (or `NNN-slug` whose `specs/NNN-slug/00-informal.md` exists), use it directly.
   - Otherwise treat the argument text as the informal spec verbatim: pick the next zero-padded 3-digit sequence `NNN`, choose a concise kebab-case `slug`, and write `specs/NNN-slug/00-informal.md` using `write_file`.
4. **Stage 1 — Delegate to `spec-specifier`**:
   Call `invoke_subagent` with:
   - `TypeName`: `"spec-specifier"`
   - `Role`: `"Stage 1 Specifier"`
   - `Prompt`: Pass the target `specs/NNN-slug/00-informal.md` path and whether autopilot is `on` or `off`.
   Wait for the subagent notification. If it returns `BLOCKED — <question>` (normal mode), relay that single question verbatim and stop.
5. **Stage 1.5 — Delegate to `spec-ux`**:
   Call `invoke_subagent` with:
   - `TypeName`: `"spec-ux"`
   - `Role`: `"Stage 1.5 UX Designer"`
   - `Prompt`: Pass `specs/NNN-slug/` and whether autopilot is `on` or `off`.
   Wait for the subagent notification:
   - If `spec-ux` reports `BLOCKED — <question>`, relay it verbatim and stop.
   - If `spec-ux` reports `SKIPPED — ...`, note the skip reason.
6. **Human review gate (or autopilot continuation)**:
   - **Normal mode**: Print the clickable paths to `specs/NNN-slug/10-tasks.md`, `specs/NNN-slug/20-acceptance/`, and `specs/NNN-slug/15-design.md` (if created), plus any open questions raised by `spec-specifier`. **Stop here** — never proceed to Stage 2 (`/build`) without human approval.
   - **Autopilot mode**: Do not pause for human review; immediately execute the `build` skill procedure for `NNN-slug` with autopilot enabled.

## What it is not

- Not an implementation command: never edit application source code, tests, or git branches during `/spec` (outside autopilot continuation).
- Not an improvised planner: every artifact must follow `docs/spec-pipeline/specifier.md` and `docs/spec-pipeline/ux.md`.

## Validation

- Level 1 structural and dry-run validation covered by `scripts/check-antigravity.sh` and `scripts/tests/antigravity.bats`.

## Margin notes

- Subagents run in isolated contexts: always pass the exact `specs/NNN-slug` identifier and autopilot state in the `invoke_subagent` `Prompt`.

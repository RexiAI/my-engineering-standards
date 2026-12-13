---
name: build
description: Run Stages 2-5 of the spec pipeline (Coder, Refactorer, Verifier, Mutation Runner, PR Opener, Deploy Verifier, Archiver) on a reviewed spec, ending in a gated draft PR. Trigger with /build or "build spec NNN-slug".
license: See repo root
---

# Spec Pipeline — Stages 2–5 (`/build`)

Executes implementation, refactoring, independent verification, mutation testing, draft PR creation, post-PR CI verification, preview deploy verification, and spec archiving for `specs/NNN-slug/` per `docs/SPEC_PIPELINE.md`.

## When to use

- User invokes `/build <NNN-slug>` (optionally with `lite`, `full`, or `autopilot`) after reviewing `10-tasks.md` and `20-acceptance/`.

## Invocation

- `/build 001-discount-system`
- `/build 001-discount-system lite`
- `/build 001-discount-system autopilot`

## Procedure

Read `docs/SPEC_PIPELINE.md` (`§Stages`, `§Stop-and-Ask decision matrix`, `§Remediation budget`, `§Lite mode`, `§Commit and push carve-out`, `§Autopilot mode`) and `docs/spec-pipeline/post-pr-loops.md` before delegating. You are the orchestrator — never implement code, run gates as a substitute for `spec-verifier`, or commit/push yourself.

1. **Judgment preflight & autopilot check**:
   - Run `scripts/judgment-preflight.sh` (exit `0` proceeds; non-zero halts only when judgment is explicitly required).
   - Run `scripts/autopilot-trigger.sh <user-arguments>`. If `autopilot`, strip the token and apply `docs/SPEC_PIPELINE.md §Autopilot mode` across all stages.
2. **Verify Stage-1 artifacts**:
   Confirm `specs/<slug>/10-tasks.md` and `specs/<slug>/20-acceptance/` exist:
   - In normal mode, if missing, instruct the user to run `/spec <slug>` first and stop.
   - In autopilot mode, if missing but `specs/<slug>/00-informal.md` exists, run Stage 1 (`spec-specifier` then `spec-ux`) first; otherwise stop.
3. **Ensure branch & resolve pipeline mode (`lite` vs `full`)**:
   - Run `scripts/resolve-pipeline-mode.sh <slug> <mode-args>` (`docs/SPEC_PIPELINE.md §Lite mode`). Never classify size or mode manually; respect tier refusals on `stderr`.
4. **Delegate Stages 2–4 sequentially via `invoke_subagent`** (pass `<slug>`, mode `lite`/`full`, autopilot `on`/`off`, and retry counters `SPEC_LOOP_COUNT`, `SPEC_PHASE1_RETRIES`, `SPEC_PHASE2_RETRIES`):
   - **`full` mode**: `spec-coder` → `spec-refactorer` → `spec-verifier`.
   - **`lite` mode**: `spec-coder` → `spec-verifier` (`spec-refactorer`, `spec-mutation-runner`, `spec-ux`, and `spec-deployer` are skipped; `spec-verifier` writes the lite `30-report.md`).
5. **Phase-1 remediation loop (max 3 attempts)**:
   - If `spec-verifier` reports `FAIL` or `BLOCK`, route behavior failures to `spec-coder` and structural/complexity failures to `spec-refactorer` (or `spec-coder` in `lite` mode), then re-invoke `spec-verifier` for **scoped re-verification** of only the previously failing gates.
   - Cap: **max 3** cycles. On the 3rd failure, stop immediately, relay the failing gate IDs and last evidence from `specs/<slug>/25-verification.md` verbatim, and escalate to the human.
6. **Stage 5a (`full` mode only) — `spec-mutation-runner`**:
   - Run only after `spec-verifier` reports `PASS`.
   - Invoke `spec-mutation-runner` to run bounded mutation testing (`scripts/run-mutation.sh`) and write `specs/<slug>/30-report.md`. If the report is not green, stop and relay it.
7. **Stage 5b — `spec-pr-opener` (open draft PR)**:
   - Invoke `spec-pr-opener` for **Stage 5b only** (verify `30-report.md` green, run `scripts/check-audit-trail.sh <slug>`, create one conventional commit per task on `spec/<slug>`, push, open draft PR, and record the `PR:` line + `runs.jsonl`). Do not archive yet.
8. **Phase-2 post-PR CI loop (max 3 rounds, independent counter)**:
   - Invoke `spec-verifier` in post-PR CI check mode for the draft PR URL.
   - On CI `FAIL`, route the diagnosed fix to `spec-coder` (behavior) or `spec-refactorer` (structure, or `spec-coder` in `lite`), invoke `spec-pr-opener` in fix-round re-push mode, then re-invoke `spec-verifier` for a scoped CI re-check. Stop and escalate on the 3rd CI `FAIL`.
9. **Stage 5c (`full` mode) & Stage 5d (final archive)**:
   - In `full` mode, invoke `spec-deployer` (Stage 5c, Phase-3 max 3 attempts). If live-preview E2E is required for a frontend repo, invoke `e2e-runner` against the Vercel preview URL and pass its artifact summary to `spec-deployer` so `specs/<slug>/40-deploy.md` records ground-truth E2E evidence. If `40-deploy.md` ends in `ESCALATED`, stop without archiving.
   - Invoke `spec-pr-opener` for **Stage 5d** (`scripts/check-audit-trail.sh --require-deploy <slug>` in `full` mode, `scripts/archive-spec.sh <slug>`, `scripts/check-specs-archived.sh`, commit `docs(changes): archive <slug>` + `runs.jsonl`, and push).
   - Report the final draft PR URL.

### Unattended `run_workflow` orchestration (optional)

When running in autopilot with workspace command permissions pre-approved, you may execute the sequential `agent(type_name="spec-...", ...)` stages inside Antigravity's `run_workflow` Python tool to enforce retry counters in Python code. Note that `run_workflow` auto-denies uncached interactive approval prompts, so prefer direct `invoke_subagent` calls whenever interactive `ask` prompts (such as `git push`) may require user confirmation.

## What it is not

- Never bypasses `spec-verifier` or `30-report.md` preconditions before invoking `spec-pr-opener`.
- Never pushes to `main`/`master`, creates git tags, or modifies gate thresholds.

## Validation

- Level 1 structural validation covered by `scripts/check-antigravity.sh` and `scripts/tests/antigravity.bats`.

## Margin notes

- Always enforce information barriers in prompts: never include contents or summaries of `00-informal.md` when briefing `spec-coder`, `spec-verifier`, `spec-mutation-runner`, `spec-pr-opener`, or `spec-deployer`, and never include `specs/**` contents when briefing `spec-refactorer`.

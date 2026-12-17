# 049 — Two-agent spec pipeline

Status: informal spec, raw material only. **Stage 1 for spec 049 has not been
run.** There is no `10-tasks.md` and no `20-acceptance/` here; those are written
by a later `/spec` pass, not by this file.

Accompanying ADR: `docs/adr/0035-two-agent-spec-pipeline.md` (Proposed).

## Goal

Reduce the spec pipeline from 5 LLM agents (`spec-pipeline`, `spec-specifier`,
`spec-builder`, `spec-verifier`, `spec-pr-opener`) down to **2 LLM agents**:

1. **`spec-specifier`** — Stage 1 (`/spec`). Reads `00-informal.md`, produces
   `10-tasks.md`, `20-acceptance/`, and conditional `15-design.md`, then stops
   at the human review gate.
2. **`spec-builder`** — Stage 2 (`/build`). Blind to `00-informal.md`, denied
   edit access to `20-acceptance/**` and all gate/evidence/driver scripts.
   Implements tasks, tests, structural compliance, and writes `30-report.md` and
   `32-final-audit.md`.

Everything else in the pipeline — preflight, stage sequencing, local verification
gates, mutation evidence, commit/push/draft-PR, post-PR CI checks, deploy
verification, stage-5d archive, and bounded max-3 retry loops — becomes
deterministic scripts.

## Why

- ADR 0032 already retired Refactorer, Mutation Runner, Deployer, and UX
  Designer into scripts/skills.
- The three remaining non-creative agents (`spec-pipeline`, `spec-verifier`,
  `spec-pr-opener`) spend LLM contexts on deterministic orchestration,
  duplicated gate checks, and mechanical git/PR commands.
- Keeping two distinct agents preserves the only two load-bearing LLM
  boundaries:
  1. The human review gate between informal requirements and implementation.
  2. The anti-gaming isolation between the builder, `00-informal.md`,
     `20-acceptance/**`, and the gate/PR scripts.

## Required Changes

### 1. Retire three agents
Remove from `agents/`, `opencode.json`, `config/model.local.env.example`, and
any references checked by `scripts/check-orchestration.sh`:
- `agents/spec-pipeline.md`
- `agents/spec-verifier.md`
- `agents/spec-pr-opener.md`

Keep non-pipeline agents untouched (`agents/pr-review.md`, `agents/e2e-runner.md`).

### 2. Deterministic PR & archive script (`scripts/open-spec-pr.sh`)
Replace `spec-pr-opener` with a deterministic script supporting stage 5b
(commit per task, push `spec/NNN-slug`, open draft PR) and stage 5d (run
`scripts/archive-spec.sh`, commit archive + `runs.jsonl`, push `spec/NNN-slug`).

Hard preconditions enforced in code before any git write:
- Refuse `main`, `master`, or any branch not matching `spec/NNN-slug`.
- Refuse if `specs/NNN-slug/30-report.md` is missing or any configured gate
  (including `## Mutation testing`) is not green.
- Never force-push, never merge, never create git tags, never delete branches
  (T3 universal prohibitions).
- Support `--dry-run` for self-tests and safe inspection.

### 3. Deterministic build driver (`scripts/run-spec-build.sh`)
Replace `spec-pipeline` orchestration for `/build` and `/autopilot`:
- Runs `scripts/judgment-preflight.sh` (fail-open unless required).
- Confirms `10-tasks.md` and `20-acceptance/` exist (in autopilot, runs Stage 1
  if `00-informal.md` exists).
- Invokes `spec-builder`, then runs the deterministic local gates (tests,
  scenario traceability, `scripts/check-code-principles.sh`,
  `scripts/run-mutation.sh --evidence`).
- Phase 1 (local gates): on gate failure, routes failing gate IDs + evidence
  back to `spec-builder`, max 3 rounds, then hard stop.
- Calls `scripts/open-spec-pr.sh --stage 5b` once all local gates + mutation are
  green.
- Phase 2 (post-PR CI): checks CI status via `gh`; on FAIL routes logs back to
  `spec-builder` and re-pushes via `scripts/open-spec-pr.sh`, max 3 rounds
  (independent counter).
- Stage 5c / Phase 3 (deploy): runs `scripts/verify-production-deploy.sh`,
  bounded max 3 rounds (independent counter).
- Stage 5d: runs `scripts/open-spec-pr.sh --stage 5d` to archive and push.
- Preserves autopilot decision logging (`scripts/autopilot-decisions.sh`) and
  morning report generation (`scripts/autopilot-report.sh`).

### 4. Simplify commands & skills
- `/spec` (`commands/spec.md` and `.agents/skills/spec/SKILL.md`): run
  `scripts/judgment-preflight.sh`, confirm `00-informal.md`, invoke
  `spec-specifier` directly, stop at the human review gate.
- `/build` (`commands/build.md` and `.agents/skills/build/SKILL.md`) and
  `/autopilot` (`commands/autopilot.md` and `.agents/skills/autopilot/SKILL.md`):
  invoke `scripts/run-spec-build.sh` (or the equivalent direct flow in
  Antigravity/OpenCode) without referencing `spec-pipeline`, `spec-verifier`, or
  `spec-pr-opener`.

### 5. Retire split/single capability-resolver machinery
Since `spec-verifier` is retired, there is only one build profile (one builder +
deterministic gates). Retire `scripts/resolve-pipeline-mode.sh`,
`scripts/check-capability-env.sh`, `config/capability.local.env.example`, and
update `docs/spec-pipeline/harness-modes.md` (or remove it cleanly if superseded).
Ensure `spec-builder`'s edit deny list covers `scripts/open-spec-pr.sh` and
`scripts/run-spec-build.sh`.

### 6. Docs, Governance & CI gates
- Update `docs/GOVERNANCE.md`: move T2 remote-write carve-out to
  `scripts/open-spec-pr.sh`; remove retired agents from the agent-to-tier table.
- Update `docs/SPEC_PIPELINE.md`, `docs/spec-pipeline/*.md`, `AGENTS.md`, and
  `docs/ANTIGRAVITY.md` to reflect the 2-agent architecture.
- Update and pass all self-CI gates:
  - `scripts/check-orchestration.sh`
  - `scripts/check-model-env.sh`
  - `scripts/check-antigravity.sh`
  - `scripts/check-agent-line-cap.sh`
  - `scripts/check-skills.sh`
  - `scripts/check-doc-section-refs.sh`
- Add shell self-tests for `scripts/open-spec-pr.sh` and
  `scripts/run-spec-build.sh`.

## Out of Scope

- Changing `pr-review` or `e2e-runner`.
- Changing any gate threshold (complexity ≤ 6, mutation ≥ 80%, max-3 phase
  budgets).
- Merging `spec-specifier` and `spec-builder` into a single agent.
- Allowing auto-merge or direct pushes to `main`.

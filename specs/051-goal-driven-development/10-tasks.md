# 051 — Tasks: Goal-Driven Development pipeline integration

Design: skipped (no UI surface)

Numbering note: `051` is provisional until the unmerged 049/050 branches land.
Renumber the spec folder, branch, and scenario IDs if they claim `051`.

## Task 1 — ADR 0036: goal-driven mode as a bounded inner loop in the spec pipeline

Add `docs/adr/0036-goal-driven-pipeline-mode.md` from `templates/ADR.md` and
index it in `docs/adr/README.md`. Governance requires an ADR because this adds
a pipeline artifact, a builder procedure, and a gate id.

Acceptance criteria:

- `docs/adr/0036-goal-driven-pipeline-mode.md` exists with the template's
  headings in order: `## Title`, `## Status`, `## Context`, `## Decision`,
  `### Alternatives Considered`, `## Consequences`, `## Compliance`,
  `## Notes`. Status is `Proposed`.
- `## Decision` states, in full sentences: GDD is a bounded inner loop inside
  the SDD spec pipeline (`SDD outside, GDD inside`); the goal contract is the
  separate artifact `specs/NNN-slug/12-goal.md`; attempt records are markdown
  files under `specs/NNN-slug/50-attempts/`; the inner-loop default budget is
  max 30 attempts and stop after 5 consecutive non-improving attempts, and it
  is independent of the max-3 Phase 1/2/3 remediation budgets; the new
  deterministic gate id is `goal-contract`; the builder may not edit
  `12-goal.md`, the verifier, or fenced paths; the human gate, human PR review,
  and no-auto-merge rules are unchanged.
- `### Alternatives Considered` is a table with at least four rows: standalone
  `/goal` skill, loop-engineering L2 optimization loop, eval-driven hillclimb,
  docs-only explainer — each with pros and cons.
- `docs/adr/README.md` has a row for `0036` linking
  `0036-goal-driven-pipeline-mode.md` with status `Proposed`.

## Task 2 — Goal contract artifact contract and Specifier rules

Add the shared contract doc `docs/spec-pipeline/goal-contract.md` and update
the Stage 1 docs to emit `12-goal.md` only when the command test passes.

Acceptance criteria:

- `docs/spec-pipeline/goal-contract.md` exists and states the command test:
  emit `12-goal.md` only when a yes/no verifier command can be written; if it
  cannot, omit `12-goal.md` and use SDD — never invent a verifier or goal.
- The contract doc defines the six required sections and their content:
  `## Goal` (measurable target and baseline), `## Verification` (exact command,
  fixed fixture/dataset, success token `GOAL MET`, failure token `NOT YET`),
  `## Guard metrics` (checks that must stay green), `## Fences` (a fenced code
  block with one path/glob per line), `## Budget` (max attempts default 30,
  stall rule default 5 consecutive non-improving attempts, stop-and-report on
  exhaustion), and `## Delivery` (before/after metric, kept/discarded attempts).
- `docs/SPEC_PIPELINE.md` §Artifact layout lists `12-goal.md` as the optional
  Stage 1 goal contract (measurable-goal specs only) and `50-attempts/` as the
  Stage 2 attempt-record folder (one markdown file per attempt). The shared
  files list in §Stage files names `docs/spec-pipeline/goal-contract.md`.
- `docs/spec-pipeline/specifier.md` carries the command-test emission rule and
  the six required sections; it does not alter the `10-tasks.md` or
  `20-acceptance/` format.
- `agents/spec-specifier.md` names `12-goal.md` as an optional Stage 1 output
  and the agent file remains under the 120-line prompt cap
  (`scripts/check-agent-line-cap.sh`).

## Task 3 — Goal contract and verifier templates

Add `templates/GOAL.md` and `templates/goal-verify.sh` as the reusable shapes
for a consuming repo.

Acceptance criteria:

- `templates/GOAL.md` contains the six headings in order — `## Goal`,
  `## Verification`, `## Guard metrics`, `## Fences`, `## Budget`,
  `## Delivery` — with placeholders for baseline, exact verifier command,
  `GOAL MET`/`NOT YET`, guard checks, a fenced path list, budget defaults
  30 and 5, and delivery fields.
- `templates/goal-verify.sh` starts with `#!/usr/bin/env bash` and
  `set -euo pipefail`, and its main sequence checks in this order: (1) fences
  via git diff, (2) guard metrics, (3) primary metric.
- A fence violation prints a line containing `FAIL:` and exits non-zero without
  running the guard or metric commands; a guard-metric failure exits non-zero
  before running the primary metric command.
- When the primary metric meets the goal the script prints `GOAL MET` and exits
  0; when it does not, it prints `NOT YET` and exits non-zero.

## Task 4 — Builder goal loop, attempt records, permissions, and report

Update Stage 2 to run the bounded goal loop when `12-goal.md` exists.

Acceptance criteria:

- `docs/spec-pipeline/builder.md` has a goal-loop section: when `12-goal.md`
  exists, run the verifier once before edits to capture the baseline; for each
  attempt change code, run the verifier, keep the change only when the primary
  metric improves and guard metrics stay green, otherwise discard it and
  restore the pre-attempt state; log every attempt.
- The builder never edits `12-goal.md`, the verifier command/script, fenced
  paths, or guard-metric tests.
- The loop stops on `GOAL MET`, after 30 attempts, or after 5 consecutive
  non-improving attempts (whichever comes first). Exhaustion stops the loop and
  reports; it never continues automatically. This budget is independent of and
  does not consume the max-3 Phase 1/2/3 gate-failure remediation budgets.
- Attempt records are one markdown file per attempt at
  `specs/NNN-slug/50-attempts/NN-<slug>.md` (two-digit zero-padded attempt
  number, lowercase kebab slug). Each file carries the labels `Strategy:`,
  `Metric before:`, `Metric after:`, `Decision:` (`kept` or `discarded`),
  `Files touched:`, and a `Diff:` fenced block containing the attempted patch
  (empty block when the attempt changed no tracked file). The builder restores
  the pre-attempt state from that saved diff before the next attempt. A new
  attempt adds a new file; an existing attempt file is not overwritten.
- `docs/spec-pipeline/builder.md` and `docs/spec-pipeline/audit-contract.md`
  require `30-report.md` to carry a `## Goal` section when `12-goal.md` exists:
  baseline, final metric, attempt count, kept/discarded counts, and the final
  verifier output.
- `agents/spec-builder.md` states the goal-loop rules and the never-edit rule
  and stays under the 120-line cap.
- `opencode.json` and `agents/spec-builder.md` deny the builder editing
  `specs/*/12-goal.md` and `**/goal-verify*`; `specs/*/50-attempts/**` remains
  writable by the builder.

## Task 5 — Deterministic goal-contract gate wired into the pipeline

Add `scripts/check-goal-contract.sh` and wire it into the local gates as gate
id `goal-contract`.

Acceptance criteria:

- `scripts/check-goal-contract.sh` is executable and accepts
  `<slug> [SPECS_DIR]` plus an optional `--base <ref>` (default
  `SPEC_BASE_REF` or `main`).
- When `specs/<slug>/12-goal.md` does not exist the script exits 0 and reports
  that there is no goal contract; a spec without a goal contract never fails
  this gate.
- When `12-goal.md` exists the script fails (exit 1) with explicit `FAIL`
  lines for: a missing or empty required section; a missing or empty
  `Verifier path:` line in `## Verification`; a verifier path not listed in
  `## Fences`; missing `GOAL MET` or `NOT YET` token in `## Verification`; an
  empty `## Fences` block; a `## Budget` without an attempt cap and stall
  rule; missing attempt-record labels or an invalid `Decision:` in any
  `50-attempts/*.md`; or, when `30-report.md` exists, a missing or empty
  `## Goal` section.
- The script checks the diff against the `## Fences` paths (tracked changes
  against the base ref plus untracked files) before reporting a pass: if a
  fenced path changed it exits 1 and names the path. If the base ref cannot be
  resolved it exits 2 (fail closed), never 0.
- `scripts/run-spec-build.sh` runs `goal-contract` in the local gate set:
  `run_one_local_gate` has a `goal-contract` case calling the script with the
  slug; `run_phase1_loop` includes it in the gates array; the script supports
  the `SPEC_GOAL_CONTRACT_CMD` override used by tests.
- `commands/build.md`, `agents/spec-builder.md`, and
  `docs/spec-pipeline/builder.md` name gate id `goal-contract` and
  `scripts/check-goal-contract.sh`; `scripts/tests/run-spec-build.bats` stubs
  the script and asserts the gate is executed.

## Task 6 — Worked endpoint-p95 example, pilot runbook, and practitioner source

Document how to apply the flow to a real project and record the article source.

Acceptance criteria:

- `docs/spec-pipeline/goal-contract.md` carries a worked endpoint-p95 goal
  contract example for the `cuadra-erp` pilot: baseline, measurable target
  (for example p95 below 200 ms with 100 concurrent users), exact verifier
  command, `Verifier path:`, fixed dataset fixture, guard metrics, fences
  block, budget defaults, and delivery fields.
- `docs/spec-pipeline/goal-contract.md` carries a pilot runbook using
  `cuadra-erp` as the target project: confirm it has a cheap repeatable
  verifier and a non-regression guard; write `00-informal.md`; run `/spec` and
  confirm `12-goal.md`; run `/build`; check baseline measurement, attempt
  records in `50-attempts/`, kept/discarded decisions, final verifier output in
  `30-report.md`, and human review of the diff.
- `docs/OFFICIAL_REFERENCES.md` practitioner-sources table adds a row for
  <https://www.webreactiva.com/blog/goal-driven-development> describing what it
  informed and a trust note stating it is a practitioner blog whose figures are
  cited from other sources, not measured here.

## Task 7 — Archive goal evidence into the long-lived change record

Extend `scripts/archive-spec.sh` so a finished goal-driven spec keeps its
experiment evidence in `docs/changes/NNN-slug.md` when the spec folder is
removed.

Acceptance criteria:

- When `12-goal.md` exists, `scripts/archive-spec.sh` embeds the goal contract
  content in `docs/changes/NNN-slug.md` (the existing top-level `NN-*.md`
  artifact handling covers the file; the archive proves the content is there).
- When `50-attempts/*.md` exist, the archive adds a `## Goal attempts` section
  listing each attempt in order with its strategy, metric before/after, and
  decision (`kept`/`discarded`).
- Specs without `12-goal.md` archive unchanged — no empty goal sections.
- `scripts/tests/` covers the archive output for a goal-driven spec and for a
  non-goal spec.

## Resolved questions (2026-12-18)

1. **Archive retention** — default: yes; Task 7 embeds the goal contract and a
   `50-attempts/` summary in the archived change record.
2. **Verifier path protection** — default: yes; `## Verification` requires a
   `Verifier path:` line and the gate checks it is listed in `## Fences`.
3. **Discard mechanism** — default: embed the attempted diff in a fenced block
   inside `50-attempts/NN-<slug>.md`; restore from it.
4. **Report evidence enforcement** — default: yes; the goal-contract gate fails
   when `30-report.md` exists without `## Goal`.
5. **Pilot project** — `cuadra-erp` (endpoint p95 example in the worked example
   and pilot runbook).

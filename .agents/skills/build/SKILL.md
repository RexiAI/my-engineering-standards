---
name: build
description: Trigger the spec pipeline's build stages on a reviewed spec, ending in a gated draft PR. Trigger with /build or "build spec NNN-slug".
license: See repo root
---

# Build (`/build`)

# Goal

Hand a reviewed spec to the canonical build procedure in `commands/build.md`
and `scripts/run-spec-build.sh` so `spec-builder` and the deterministic scripts
turn it into a gated draft PR.

# Why

A trigger surface that restates a stage list, a gate list, or a procedure drifts
from the command and driver that own it. This skill keeps only the load condition,
harness bridge, and pointer, so there is one owner for the build order.

# Completion criteria

- The run reached a draft PR through `commands/build.md` and `scripts/run-spec-build.sh`,
  with `spec-builder` as the sole build agent.
- Gate evidence, mutation evidence, deploy evidence, and the archive all came from
  their named deterministic scripts.
- Only `scripts/open-spec-pr.sh` committed, pushed, or opened the draft PR.

# Gates

Gate ids `traceability`, `complexity-and-principles`, `secrets`, `mutation`,
`audit-trail`, and `goal-contract` are owned by the scripts
`scripts/run-spec-build.sh` invokes, and
evidence goes through `scripts/record-gate-run.sh`. Remediation stays inside the
independent max-3 budgets in `docs/SPEC_PIPELINE.md §Remediation budget`: a
repeated failure escalates to the human, never an unbounded loop.

## When to use

- User invokes `/build <NNN-slug>` (optionally with `autopilot`) after reviewing
  `10-tasks.md` and `20-acceptance/`.
- The user asks to run the build stages for a prepared spec.

## Invocation

- `/build 001-discount-system`
- `/build 001-discount-system autopilot`

## Procedure

Read `commands/build.md` and follow it. In Antigravity harness mode, invoke
`spec-builder` via `invoke_subagent` (or pass a `SPEC_BUILDER_CMD` wrapper) and
run `scripts/run-spec-build.sh <NNN-slug>` for the deterministic gate, PR
(`scripts/open-spec-pr.sh`), CI, deploy, and archive phases.

## What it is not

- Not a second procedure: it never bypasses `commands/build.md` or
  `scripts/run-spec-build.sh`.
- Not a push surface: only `scripts/open-spec-pr.sh` commits, pushes, and opens the PR.

## Validation

- Level 1 structural validation is covered by `scripts/check-antigravity.sh` and
  `scripts/tests/antigravity.bats`.

## Margin notes

- If the command and this skill disagree, the command wins and this file is the
  defect.

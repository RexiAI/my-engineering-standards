---
name: build
description: Trigger the spec pipeline's build stages on a reviewed spec, ending in a gated draft PR. Trigger with /build or "build spec NNN-slug".
license: See repo root
---

# Build (`/build`)

# Goal

Hand a reviewed spec to the canonical build procedure in `commands/build.md`
so one dispatcher turns it into a gated draft PR.

# Why

A trigger surface that restates a stage list, a gate list, or a procedure drifts
from the command that owns it. This skill keeps only the load condition and the
pointer, so there is one owner for the build order.

# Completion criteria

- The run reached a draft PR through `commands/build.md`, not through steps
  copied here.
- The resolved profile, the deploy evidence, and the archive all came from their
  named scripts.
- This skill named no step the command does not own.

# Gates

Gate ids `traceability`, `complexity-and-principles`, `secrets`, `mutation`, and
`audit-trail` are owned by the scripts the command names, and evidence goes
through `scripts/record-gate-run.sh`. Remediation stays inside the max-3 budget
in `docs/SPEC_PIPELINE.md §Remediation budget`: a repeated failure escalates to
the human, never an unbounded loop.

## When to use

- User invokes `/build <NNN-slug>` (optionally with `lite`, `full`, or
  `autopilot`) after reviewing `10-tasks.md` and `20-acceptance/`.
- The user asks to run the build stages for a prepared spec.

## Invocation

- `/build 001-discount-system`
- `/build 001-discount-system autopilot`

## Procedure

Read `commands/build.md` and follow it. It is the single canonical build
procedure; this skill adds no stage order, gate invocation, or step of its own.

## What it is not

- Not a second procedure: it never bypasses `commands/build.md` or restates its
  steps.
- Not a push surface: only `spec-pr-opener` commits, pushes, and opens the PR.

## Validation

- Level 1 structural validation is covered by the repository's harness gates.

## Margin notes

- If the command and this skill disagree, the command wins and this file is the
  defect.

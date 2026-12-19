# Architecture Decision Record (ADR)

## Title

Goal-driven development as a bounded inner loop inside the spec pipeline

## Status

Proposed

## Context

The SDD spec pipeline turns an informal request into reviewed tasks, acceptance
scenarios, tests, and a gated PR. Some tasks have a cheap, repeatable yes/no
verifier — for example, an endpoint latency target with a fixed dataset — where
small iterative attempts can move a measured metric toward a goal. Leaving that
iteration unstructured invites unbounded retries and silent goal editing.

The pipeline needs a bounded, auditable way to run goal-driven development
(GDD) without becoming a second pipeline or weakening the existing human gates.

## Decision

GDD is a bounded inner loop inside the SDD spec pipeline: **SDD outside, GDD
inside**. Stage 1 writes the goal contract as the separate artifact
`specs/NNN-slug/12-goal.md` only when a yes/no verifier command can be written;
otherwise the spec stays pure SDD with no goal contract.

Attempt records are one markdown file per attempt under
`specs/NNN-slug/50-attempts/`, carrying the strategy, metric before and after,
decision, files touched, and the attempted diff. The inner loop's default budget
is max 30 attempts and stop after 5 consecutive non-improving attempts. This
goal-loop budget is independent of the max-3 Phase 1/2/3 gate-failure
remediation budgets and does not consume them.

The new deterministic gate id is `goal-contract`, implemented by
`scripts/check-goal-contract.sh`. The builder may not edit `12-goal.md`, the
verifier, or fenced paths, nor guard-metric tests. The verifier path listed in
`## Fences` must exist on the base branch before the spec branch; the fence
diff rejects a new, untracked, or changed verifier path against that base. The
human gate, human PR review, and no-auto-merge rules are unchanged.

### Alternatives Considered

| Alternative | Pros | Cons |
|---|---|---|
| Standalone `/goal` skill | Small surface; usable outside the spec pipeline | Bypasses task review, acceptance tests, and the pipeline gates; no archived spec evidence |
| Loop-engineering L2 optimization loop | Rich loop controls and telemetry | Overlaps the SDD pipeline lifecycle and duplicates its stopping and reporting rules |
| Eval-driven hillclimb | Strong metric search loop | A separate framework and artifact set; heavier than a builder inner loop needs |
| Docs-only explainer | Zero implementation cost | No mechanical gate, no attempt records, no enforcement; tempts unbounded edits |

## Consequences

Measurable-goal specs gain an auditable baseline, attempt log, and final
verifier output in `30-report.md` and the archived change record. Specs without
a yes/no verifier remain unchanged SDD. The builder gains a goal-loop procedure
and a deterministic gate, while the max-3 remediation budgets and human review
stay intact.

## Compliance

`scripts/check-goal-contract.sh` validates the goal contract shape, attempt
records (including the Diff block and filename pattern), report `## Goal`
evidence, fence violations, and the base-branch verifier precondition. It runs
as the `goal-contract` gate in `scripts/run-spec-build.sh` and as a
`scripts/open-spec-pr.sh` precondition when `12-goal.md` exists. The builder's
edit permissions deny `12-goal.md` and the `goal-verify*` verifier filename
convention; the deterministic fence diff against the base ref enforces that the
contract's actual verifier path is unchanged.

## Notes

- 2026-12-18: Decision recorded (spec 051).

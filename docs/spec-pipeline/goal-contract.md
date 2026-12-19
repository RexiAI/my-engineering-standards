# Goal contract (12-goal.md)

Shared contract for measurable-goal specs. Stage 1 emits `12-goal.md` only when a yes/no verifier command can be written. A spec whose verifier command cannot be written omits `12-goal.md` and uses SDD. The Specifier never invents a verifier or a goal.

## Goal

State the measurable target and the baseline it starts from. Both must be
numeric or otherwise decidable from the verifier output.

## Verification

The verifier is the single source of truth for the goal. Record:

- the exact command to run;
- a `Verifier path:` line naming the script (repo-relative) that the command
  executes;
- the fixed fixture/dataset it reads, so runs are comparable;
- the success token `GOAL MET` and the failure token `NOT YET` that the
  verifier prints.

The `Verifier path:` must also be listed in `## Fences`. The verifier script
must already exist on the base branch (default `main`) before the spec branch
starts; a verifier added on the spec branch or left untracked is a fence
violation and the gate/template report that explicit precondition. Commit the
verifier to the base branch in a prior change, not in the goal spec PR.

## Guard metrics

List the checks that must stay green for every attempt. A guard metric failure
invalidates the attempt even when the primary metric improves.

## Fences

List every path or glob the builder must not edit, including the verifier path
(which must exist on the base branch before the spec branch). Use a fenced code
block with one path or glob per line:

```
scripts/goal-verify.sh
tests/goal-fixtures/
```

## Budget

Defaults: max attempts 30, stall rule 5 consecutive non-improving attempts.
Stop-and-report on exhaustion; an exhausted loop never continues automatically.
This budget is independent of the max-3 Phase 1/2/3 gate-failure remediation
budgets.

## Delivery

Record the before/after metric and the kept/discarded attempts in
`30-report.md`, plus the final verifier output. Each attempt lives in
`50-attempts/NN-<slug>.md` with its strategy, metric before/after, decision,
files touched, and diff.

## Worked example — cuadra-erp endpoint p95

````markdown
# 12-goal.md — cuadra-erp endpoint p95

## Goal

Baseline: p95 latency 420 ms for GET /api/orders at 100 concurrent users.
Target: p95 latency below 200 ms with 100 concurrent users.

## Verification

Exact command: `bash scripts/goal-verify.sh`
Verifier path: scripts/goal-verify.sh
Fixed fixture/dataset: `tests/fixtures/cuadra-erp/orders-100k.json`
Success token: `GOAL MET`
Failure token: `NOT YET`

## Guard metrics

- `npm test -- --run` stays green
- `npm run typecheck` stays green

## Fences

```
scripts/goal-verify.sh
tests/fixtures/cuadra-erp/orders-100k.json
tests/guard/
```

## Budget

Max attempts: 30
Stall rule: 5 consecutive non-improving attempts
Stop-and-report on exhaustion.

## Delivery

Metric before: 420 ms p95
Metric after: <final p95>
Kept attempts: <kept>
Discarded attempts: <discarded>
````

## Pilot runbook — cuadra-erp

1. Confirm `cuadra-erp` has a cheap repeatable verifier and a non-regression
   guard, and that the verifier script already exists on the base branch before
   writing the spec (commit a new verifier on the base branch first; a new or
   untracked verifier on the spec branch fails the fence check).
2. Write `specs/NNN-slug/00-informal.md` describing the endpoint-p95 goal.
3. Run `/spec` and confirm it emitted `specs/NNN-slug/12-goal.md` with the six
   required sections.
4. Run `/build`.
5. Check the baseline measurement in `30-report.md` `## Goal`.
6. Check attempt records in `specs/NNN-slug/50-attempts/` and the kept/discarded
   decisions on each attempt.
7. Check the final verifier output in `30-report.md`.
8. Complete human review of the diff; human PR review and the human gate are
   unchanged.

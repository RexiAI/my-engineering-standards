# 12-goal.md — <slug>

## Goal

Baseline: <measured baseline>
Target: <measurable target>

## Verification

<!-- The verifier script must exist on the base branch before this spec branch. -->
Exact command: `<exact verifier command>`
Verifier path: scripts/goal-verify.sh
Fixed fixture/dataset: `<fixed fixture or dataset path>`
Success token: `GOAL MET`
Failure token: `NOT YET`

## Guard metrics

- `<guard check command>` must stay green
- `<second guard check command>` must stay green

## Fences

```
scripts/goal-verify.sh
<fenced path or glob>
```

## Budget

Max attempts: 30
Stall rule: 5 consecutive non-improving attempts
Stop-and-report on exhaustion.

## Delivery

Metric before: <baseline metric>
Metric after: <final metric>
Kept attempts: <count>
Discarded attempts: <count>

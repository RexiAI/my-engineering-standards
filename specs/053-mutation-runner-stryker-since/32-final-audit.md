## Incomplete
- None for tasks 053-1 and 053-2.

## Assumed without checking
- Real Stryker 10.x behaviour with a comma-joined `--mutate` list (stub only; `--mutate` is a documented Stryker option).
- `path.matchesGlob` (Node 24 here) is assumed on child repos; Node <22 would hit the exit-3 path.

## Not exercised
- Live Stryker run; `scripts/check-audit-trail.sh`, `scripts/record-gate-run.sh`, mutation gate.

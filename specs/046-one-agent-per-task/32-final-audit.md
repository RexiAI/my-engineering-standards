# 32-final-audit.md — Specs 046/047

## Incomplete

None known in the built surface.

## Assumed without checking

- The pinned OpenCode runtime probe (1.18.18) passes locally; CI must run it in
  the job that installs the pin.
- Antigravity interactive loading was validated structurally only; no `agy`
  session was run.
- Child repos consuming `.standards` were not bootstrapped or tested.

## Not exercised

- `production` and `multi-service` conformance tiers (this repo is mvp).
- Split profile on a real task (the build ran single; split is covered by tests).
- Live deploy verification against a real Vercel preview (non-frontend repo).
- `/autopilot` end-to-end queue operation.

Each item is either outside this repo's tier, verified by the tests cited in
25-verification.md, or recorded here for the reviewer rather than silently
assumed.

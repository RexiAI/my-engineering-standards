# 32-final-audit.md — Specs 046/047

## Incomplete

None known in the built surface.

## Assumed without checking

- Pinned OpenCode runtime probe passes locally; CI runs it in the pin job.
- Antigravity interactive loading was validated structurally only.
- Child repos consuming `.standards` were not bootstrapped.

## Not exercised

- `production` and `multi-service` tiers (repo is mvp).
- Split profile on a real task.
- Live deploy against a Vercel preview (non-frontend repo).
- `/autopilot` end-to-end.

Recorded for the reviewer; each is outside this repo's tier or covered by the
tests cited in 25-verification.md.

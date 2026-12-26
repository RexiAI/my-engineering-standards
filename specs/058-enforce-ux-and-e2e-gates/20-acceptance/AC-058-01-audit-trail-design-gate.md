# Acceptance Criteria — Task 1: Frontend `15-design.md` enforcement

## AC-058-01 — Frontend spec without `15-design.md` and without `Design: skipped` fails
Given a frontend repo (containing `vercel.json` or React in `package.json`) with a spec folder
When `15-design.md` is missing and `10-tasks.md` has no `Design: skipped` line
Then `scripts/check-audit-trail.sh` exits non-zero with a clear failure message.

## AC-058-02 — Frontend spec with explicit `Design: skipped` passes
Given a frontend repo with a spec folder where `15-design.md` is absent
When `10-tasks.md` contains `Design: skipped (no UI surface)`
Then `scripts/check-audit-trail.sh` exits 0.

## AC-058-03 — Present `15-design.md` without `## Design Laws` fails
Given a spec folder containing a non-empty `15-design.md`
When `15-design.md` does not contain a `## Design Laws` heading
Then `scripts/check-audit-trail.sh` exits non-zero.

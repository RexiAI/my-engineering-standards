---
description: Run the build stages of the spec pipeline after a reviewed spec, ending in a draft PR.
---

# Goal
Turn one reviewed spec (`specs/$ARGUMENTS/`) into a gated draft PR using the
two-agent pipeline (`spec-builder` + deterministic scripts): `scripts/run-spec-build.sh`
drives `spec-builder`, local gates, mutation evidence, `scripts/open-spec-pr.sh`,
post-PR CI checks, deploy verification, and stage-5d archival.

# Why
Predictable sequencing, gate execution, bounded remediation counters, and PR
operations belong in deterministic scripts, leaving `spec-builder` focused on
tests, implementation, and structure.

# Completion criteria
- `10-tasks.md` and `20-acceptance/` exist and were reviewed before this run.
- `spec-builder` completed all tasks with every configured gate green.
- `30-report.md` is green, including the `## Mutation testing` block written by
  `scripts/run-mutation.sh --evidence`.
- `40-deploy.md` carries `Verdict: PASS` or `Verdict: SKIP`, and stage 5d archived
  the spec via `scripts/open-spec-pr.sh --stage 5d` before reporting the draft PR URL.
- A repeated failure stops at the independent max-3 remediation budget (Phases 1, 2, 3)
  and escalates to the human.

# Gates

Gate ids and owners, recorded through `scripts/record-gate-run.sh`:

- `tests` — resolved by `resolve_test_cmd` in `scripts/run-spec-build.sh` (`SPEC_TEST_CMD` override)
- `traceability` — `scripts/check-scenario-traceability.sh`
- `complexity-and-principles` — `scripts/check-code-principles.sh`
- `secrets` — `scripts/check-no-hardcoded-secrets.sh`
- `mutation` — `scripts/run-mutation.sh`
- `audit-trail` — `scripts/check-audit-trail.sh`
- `goal-contract` — `scripts/check-goal-contract.sh`

# Procedure

1. Run `scripts/run-spec-build.sh $ARGUMENTS` (which runs `scripts/judgment-preflight.sh`
   and `scripts/autopilot-trigger.sh`, verifies `specs/<slug>/10-tasks.md` and
   `20-acceptance/`, invokes `spec-builder`, runs all local gates with a max-3 Phase 1
   remediation budget, appends mutation evidence via `scripts/run-mutation.sh --evidence`,
   opens the draft PR via `scripts/open-spec-pr.sh --stage 5b`, runs the independent
   max-3 Phase 2 post-PR CI loop with `scripts/open-spec-pr.sh --stage repush`, runs
   the independent max-3 Phase 3 deploy verification via
   `scripts/verify-production-deploy.sh`, and archives via
   `scripts/open-spec-pr.sh --stage 5d`).
2. Before stage 5b, `scripts/detect-risk-profile.sh --diff <base>` may flag `risk=high`;
   high risk adds risk gates and mandatory human review, never an extra agent.
3. On any budget exhaustion (Phase 1, Phase 2, or Phase 3 — max 3 each, independent
   counters; see `docs/spec-pipeline/post-pr-loops.md` and
   `docs/SPEC_PIPELINE.md §Remediation budget`), relay the failing gate/check IDs and
   last logs verbatim and escalate to the human — never report a failing run as green
   and never attempt a 4th round.
4. Report the draft PR URL. On failure, report `30-report.md`'s explanation.

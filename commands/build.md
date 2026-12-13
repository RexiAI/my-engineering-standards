---
description: Run the build stages of the spec pipeline after a reviewed spec, ending in a draft PR.
agent: spec-pipeline
---

# Goal
Turn one reviewed spec (`specs/$ARGUMENTS/`) into a gated draft PR: a builder
implements each task, a split-only verifier checks it, scripts record deploy and
archive evidence, and the PR Opener commits, pushes, and opens the draft.

# Why
The dispatcher sequences; it does not reason. Predictable steps run in scripts
that fail deterministically, so one procedure owns the order.

# Completion criteria
- `10-tasks.md` and `20-acceptance/` exist and were reviewed before this run.
- The resolved profile is `single` or `split`; in split the verifier's verdict is
  PASS before stage 5b.
- `30-report.md` is green, including the `## Mutation testing` block written by
  `scripts/run-mutation.sh --evidence`.
- `40-deploy.md` carries `Verdict: PASS` or `Verdict: SKIP`, and the archive
  script ran before the PR Opener reported the draft PR URL.
- A repeated failure stops at the max-3 remediation budget and escalates.

# Gates

Gate ids and owners, recorded through `scripts/record-gate-run.sh`; the scripts
own their gates, so this command never re-runs one as a substitute for the
verifier.

- `traceability` — `scripts/check-scenario-traceability.sh`
- `complexity-and-principles` — `scripts/check-code-principles.sh`
- `secrets` — `scripts/check-no-hardcoded-secrets.sh`
- `mutation` — `scripts/run-mutation.sh`
- `audit-trail` — `scripts/check-audit-trail.sh`

# Procedure

1. Run `scripts/autopilot-trigger.sh $ARGUMENTS`. On `autopilot`, strip the
   token and use the disposition table in `docs/SPEC_PIPELINE.md §Autopilot mode`;
   never emit `BLOCKED` and never wait for input.
2. Confirm `specs/$ARGUMENTS/10-tasks.md` and `20-acceptance/` exist; otherwise tell the user to run `/spec $ARGUMENTS` first and stop.
3. Run `scripts/resolve-pipeline-mode.sh specs/$ARGUMENTS $ARGUMENTS` and use
   its printed profile; it is the only owner of the decision
   (`docs/spec-pipeline/harness-modes.md`). Exit 2 is a usage or
   invalid-profile error: relay stderr and stop, never a mode decision.
4. `single`: invoke `spec-builder`, then continue at step 6. `split`: invoke
   `spec-builder`, then the optional `spec-verifier` (split mode only), then
   `scripts/run-mutation.sh --evidence specs/$ARGUMENTS/30-report.md`, then
   continue at step 6 only when the verifier verdict is PASS.
5. On a verifier BLOCK, re-delegate the failing fix back to `spec-builder`, then
   re-invoke `spec-verifier` for scoped re-verification — at most **3** cycles.
   On the 3rd BLOCK relay the failing gate IDs and the last evidence from
   `25-verification.md` and escalate to the human; no 4th re-delegation, and
   stage-5 runs only after a PASS before stage-5.
6. Before stage 5b run `scripts/detect-risk-profile.sh --diff <base>`; a
   `risk=high` result adds gates and human review, never an agent. Invoke
   `spec-pr-opener` for stage 5b only: it verifies `30-report.md` green, runs
   `scripts/check-audit-trail.sh $ARGUMENTS`, commits per task, pushes the spec
   branch, and opens the draft PR.
7. Run `scripts/verify-production-deploy.sh specs/$ARGUMENTS`; it writes
   `40-deploy.md`. A FAIL or an exhausted phase-3 budget stops the run.
8. Invoke `spec-pr-opener` for stage 5d: it runs
   `scripts/archive-spec.sh $ARGUMENTS` before committing and pushing the
   archived state; no archival agent exists.
9. Run the post-PR CI check phase-2 loop: `spec-verifier` checks, a diagnosed fix goes to `spec-builder`, and `spec-pr-opener` re-pushes; each re-push re-triggers Self CI and the re-check waits for the re-triggered run.
   It is at most 3 rounds (max 3) with an independent max-3 budget, independent of Phase 1 (spec 008).
   On the 3rd FAIL relay the failing check ids and last logs verbatim, never reported as green, and escalate to the human — no 4th round.
   The loop's mechanics live in `docs/spec-pipeline/post-pr-loops.md`.
10. Report the draft PR URL. On failure, report `30-report.md`'s explanation.

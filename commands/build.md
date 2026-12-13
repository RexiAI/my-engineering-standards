---
description: Run the Builder, Verifier, and PR Opener stages of the spec pipeline after a reviewed spec, ending in a draft PR.
agent: spec-pipeline
---

Run stages 2-5 of the spec pipeline (`docs/SPEC_PIPELINE.md`) for: `specs/$ARGUMENTS/`

# Autopilot detection

Before delegating, run `autopilot-trigger.sh $ARGUMENTS` (named in
`docs/SPEC_PIPELINE.md §Autopilot mode`). When it prints
`autopilot`, remove the literal token from the arguments and run stages 2-5 in
autopilot (`docs/SPEC_PIPELINE.md §Autopilot mode`): `spec-builder`,
`spec-verifier` (split profile only), and `spec-pr-opener` resolve every ask per
the autopilot disposition and never emit a `BLOCKED` question; they never wait for input.
When it prints `normal`, behavior is unchanged. Detection is delegated to
the script; do not re-implement the token match here.

Confirm `specs/$ARGUMENTS/10-tasks.md` and `specs/$ARGUMENTS/20-acceptance/` exist.
If not, tell the user to run `/spec $ARGUMENTS` first and stop.

# Pipeline mode

Before delegating, apply the resolved profile. The rules, the resolver's script
paths, and the high-risk gates are all in `docs/SPEC_PIPELINE.md §Lite mode`
and `docs/spec-pipeline/harness-modes.md` — read those rather than guessing. The
resolver reads the spec folder and the arguments you were given, prints `single`
or `split`, reports a tier refusal on stderr, and appends one entry to
`specs/$ARGUMENTS/45-decisions.md`. Never choose the profile yourself, and never
re-implement the resolver.

When the resolved profile is `single`, run `spec-builder` → `spec-pr-opener` (5b) →
the deploy verification script → `spec-pr-opener` (5d) and skip the rest;
`spec-verifier` is not invoked. A BLOCK from a scripted gate re-delegates to
`spec-builder`, under the same phase-1 cap. The builder writes the `30-report.md`
the PR Opener accepts as green.

When the resolved profile is `split`, delegate in order: `spec-builder`, then
`spec-verifier`, then the mutation evidence script
(`scripts/run-mutation.sh --evidence specs/$ARGUMENTS/30-report.md`), then
`spec-pr-opener` (stage 5b). Each stage must report green before the next starts.
The Verifier's verdict must be PASS before stage-5 runs at all.

On a Verifier BLOCK, run the bounded phase-1 loop (docs/SPEC_PIPELINE.md
§Remediation budget): re-delegate the failing fix back to `spec-builder`, then
re-invoke `spec-verifier` for scoped re-verification — at most **3** cycles. On
the 3rd BLOCK, stop the pipeline: relay the failing gate IDs and the last
evidence from `25-verification.md` verbatim and escalate to the human; there is no
4th re-delegation. A separate post-PR CI loop exists with its own independent
max-3 budget (spec 014's territory) — this command does not implement it.

If the mutation evidence reports the suite is no longer green, stop and relay
its report; do not run the PR Opener anyway. If any stage stops with a
question or a failing gate, relay it verbatim and stop the pipeline — do not
attempt to resolve it yourself or skip ahead.

On success the PR Opener opens a draft PR. Report its URL. On failure, report
`specs/$ARGUMENTS/30-report.md`'s explanation of what failed.

# Deploy verification and archive

After stage 5b, run `scripts/verify-production-deploy.sh specs/$ARGUMENTS`; it
writes `40-deploy.md` with the deploy verdict. Then invoke `spec-pr-opener` for
stage 5d, which runs `scripts/archive-spec.sh $ARGUMENTS` before it commits and
pushes the archive. No archival agent exists; the script performs the move.

After the PR Opener reports the PR URL, run the bounded phase-2 loop (see
`docs/spec-pipeline/post-pr-loops.md §Post-PR CI check-and-remediate loop (phase 2)`):

1. Invoke `spec-verifier` for the post-PR CI check.
2. On PASS, report the PR URL and stop.
3. On FAIL, route the diagnosed fix to `spec-builder`, re-invoke
   `spec-pr-opener` to commit and push the fix round, then re-invoke
   `spec-verifier` for a scoped re-check of the previously-failing checks. Each
   re-push re-triggers the Self CI workflow; the re-check waits for the re-triggered run.
4. The loop runs at most 3 rounds: the phase-2 counter is independent of Phase 1
   and capped at max 3, per spec 008's remediation-budget section (do not
   re-declare the budget).
5. On the 3rd FAIL the pipeline stops: relay the failing check IDs and the last
   log evidence from `25-verification.md` verbatim and escalate to the human —
   no 4th round. A CI failure is never reported as green without a fixing round
   having passed; the outcome is recorded per round in `25-verification.md`.

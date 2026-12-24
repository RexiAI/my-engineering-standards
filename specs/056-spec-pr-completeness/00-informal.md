# 056 — A spec PR can never look finished while the pipeline is incomplete

## Incident (2026-12-24, PR #149)
Spec 055 ran through `/spec <slug> autopilot` inside opencode. The run hit its
outer 40-minute timeout after stage 5b (draft PR opened) and before stage 5c
(`40-deploy.md`) and 5d (archive). Result:

- The draft PR showed green CI: `Check finished specs are archived` is skipped on
  draft PRs by design (`.github/workflows/self-ci.yml`).
- The operator (an agent) reported the PR as ready after reading 2 of 3 checks;
  the third was still running.
- When the human marked it ready, `Validate` failed:
  `055-... is finished (has 30-report.md) but not archived`.
- Recovery needed two manual commands nobody documented as a pair:
  `verify-production-deploy.sh specs/<slug>` then `open-spec-pr.sh --stage 5d <slug>`.

## What to change

1. **Resume.** `scripts/run-spec-build.sh --resume <slug>`: when a spec branch already
   has an open PR and `30-report.md` is green but stage 5c and/or 5d did not run
   (no `40-deploy.md`, or no `docs/changes/<slug>.md`), run only the missing stages
   (5c, then 5d) and stop. Idempotent: if both are done, print that and exit 0.
   Never re-run stages 1–5b on resume.

2. **Visible on drafts.** In `self-ci.yml`, on draft PRs run `check-specs-archived.sh`
   in report mode: it must not fail the job, but it must emit a GitHub `::warning::`
   annotation naming each finished-but-unarchived spec and the exact recovery
   command (`scripts/run-spec-build.sh --resume <slug>`). Ready PRs and pushes to
   main keep failing exactly as today.

3. **Stop message.** When `run-spec-build.sh` stops (any reason) after stage 5b,
   its final stderr line names the resume command.

4. **Operator rule.** In `AGENTS.md` (General Rules) and `docs/spec-pipeline/pr-opener.md`:
   a spec PR is reported ready only when (a) `docs/changes/<slug>.md` exists on the
   branch and (b) `gh pr checks <n> --watch` has finished with every check passing.
   Reporting from a partial check list is forbidden.

## Acceptance
- bats: resume runs only 5c+5d when they are missing (stubbed via SPEC_DEPLOY_CMD /
  SPEC_PR_CMD), runs nothing when both exist, refuses when 30-report.md is missing
  or not green.
- bats: report mode exits 0 and prints a `::warning::` with the resume command;
  default mode still exits 1 for the same tree.
- bats: a stop after 5b prints the resume command.
- Docs grep tests for the operator rule in both files.
- Existing suites stay green. Keep the diff under 400 changed lines excluding spec files.

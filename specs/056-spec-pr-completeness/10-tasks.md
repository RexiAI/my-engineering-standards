# 056 — Spec PR completeness: tasks

Design: skipped (no UI surface)

Goal contract: none (no yes/no verifier command; SDD).

Autopilot decisions: see `45-decisions.md` (5 entries).

## Task 1 — `run-spec-build.sh --resume <slug>`
- `scripts/run-spec-build.sh` accepts `--resume <slug>` (usage line updated).
- Resume refuses (exit 1, stderr names reason) when `specs/<slug>/30-report.md` is missing or not green. Green = the rule `open-spec-pr.sh` enforces: exists, non-empty, no `FAIL`/`BLOCK` verdict, `## Mutation testing` block present without `FAIL`/`BLOCK`.
- Resume refuses (exit 1) when `specs/<slug>/40-deploy.md` has a line-start `Verdict: ESCALATED`; 5d is not invoked.
- Stage 5c is "done" iff `specs/<slug>/40-deploy.md` exists; stage 5d is "done" iff `docs/changes/<slug>.md` exists.
- When 5c not done: invoke `$SPEC_DEPLOY_CMD` (default `verify-production-deploy.sh`) for the spec, then 5d via `$SPEC_PR_CMD --stage 5d <slug>`.
- When only 5d not done: invoke only `$SPEC_PR_CMD --stage 5d <slug>`.
- When both done: invoke nothing, print a line containing `already complete`, exit 0.
- Resume never invokes the specifier, builder, local gates, mutation, `--stage 5b`, or phase-2 CI watch.
- Resume does not query `gh` for an open PR (decision 3).

## Task 2 — `check-specs-archived.sh --report`
- New `--report` flag: for each finished-but-unarchived spec prints `::warning::` containing the slug and `scripts/run-spec-build.sh --resume <slug>`; exits 0.
- No-flag invocation behaves exactly as today (exit 1 for the same tree).
- Spec-031 ESCALATED exception unchanged in both modes.
- `.github/workflows/self-ci.yml`: a draft-PR step runs `./scripts/check-specs-archived.sh --report`; existing strict step and its `if:` (ready PR / push to main) unchanged.

## Task 3 — Resume command on stop after 5b
- When `run-spec-build.sh` stops for any reason after `open-spec-pr.sh --stage 5b` succeeded (phase 2, 5c, 5d, or resume-mode failure), its final stderr line is `Resume with: scripts/run-spec-build.sh --resume <slug>`.
- Stops before 5b succeeded do not print that line.

## Task 4 — Operator rule in docs
- `AGENTS.md` §General Rules and `docs/spec-pipeline/pr-opener.md` each state: a spec PR is reported ready only when `docs/changes/<slug>.md` exists on the branch and `gh pr checks <n> --watch` finished with every check passing; reporting from a partial check list is forbidden.
- Both files contain the literal strings `docs/changes/<slug>.md` and `gh pr checks <n> --watch`.
- `check-orchestration.sh`, `check-doc-section-refs.sh` stay green.

## Constraints
- Tests are bats under `scripts/tests/`, IDs `AC-056-NN` in test names.
- Existing suites stay green. Diff < 400 changed lines excluding `specs/`.

## Open questions
- None blocking; ambiguities resolved in `45-decisions.md`.

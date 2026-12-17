# AC-049-03: Deterministic build driver (`scripts/run-spec-build.sh`)

## AC-049-11 — Happy path executes stages and gates in deterministic order
Given a spec `049-sample` with `10-tasks.md` and `20-acceptance/` present
And stubbed builder, local gates, mutation runner, `open-spec-pr.sh`, `gh` CI check, and `verify-production-deploy.sh` all succeeding
When `scripts/run-spec-build.sh 049-sample` is executed
Then the script exits 0
And the recorded call order is: `judgment-preflight.sh`, `spec-builder`, local gates (`tests`, `traceability`, `check-code-principles.sh`, `check-no-hardcoded-secrets.sh`, `check-audit-trail.sh`), `run-mutation.sh --evidence`, `open-spec-pr.sh --stage 5b`, Phase 2 CI check, `verify-production-deploy.sh`, and `open-spec-pr.sh --stage 5d`.

## AC-049-12 — Missing `10-tasks.md` or `20-acceptance/` halts in normal mode and runs Stage 1 in autopilot
Given a spec `049-sample` with `00-informal.md` present and `10-tasks.md` missing
When `scripts/run-spec-build.sh 049-sample` is executed in normal mode
Then it exits non-zero and instructs the user to run `/spec` first without invoking `spec-builder`
When `scripts/run-spec-build.sh --autopilot 049-sample` is executed with a stubbed `spec-specifier`
Then it invokes `spec-specifier` to produce `10-tasks.md` and `20-acceptance/` and continues into Stage 2
And if `00-informal.md` is also missing in autopilot mode, it hard-stops with a non-zero exit.

## AC-049-13 — Phase 1 local gate failure caps at 3 rounds and blocks PR creation
Given a spec `049-sample` whose local gate fails on every attempt
When `scripts/run-spec-build.sh 049-sample` is executed
Then `spec-builder` receives the failing gate IDs and evidence on each retry
And the driver stops after 3 Phase 1 remediation rounds with a non-zero exit
And `scripts/open-spec-pr.sh` is never invoked.

## AC-049-14 — Phase 2 post-PR CI failure caps at 3 rounds independent of Phase 1
Given a spec `049-sample` that succeeds in Phase 1 (after 2 retries) and opens the draft PR via `--stage 5b`
And the stubbed `gh` CI check returns FAIL on every attempt
When `scripts/run-spec-build.sh 049-sample` runs Phase 2
Then it routes the failing check IDs and logs to `spec-builder` and re-pushes via `scripts/open-spec-pr.sh --stage repush`
And it runs a full 3 rounds independent of Phase 1's counter, then hard-stops with a non-zero exit without starting Phase 3 or Stage 5d.

## AC-049-15 — Phase 3 deploy verification waits for Phase 2 green and caps at 3 rounds
Given a spec `049-sample` whose Phase 2 CI check succeeds
And `scripts/verify-production-deploy.sh` fails on every attempt
When `scripts/run-spec-build.sh 049-sample` runs Phase 3
Then `verify-production-deploy.sh` is invoked only after Phase 2 is green
And Phase 3 stops after 3 rounds independent of Phases 1 and 2 with a non-zero exit
And Stage 5d archive is not invoked.

## AC-049-16 — Autopilot records decisions, writes morning report, and halts queue on hard stop
Given an autopilot queue `049-first 049-second` where `049-first` hits a hard stop
When `scripts/run-spec-build.sh --autopilot 049-first 049-second` is executed
Then `scripts/autopilot-decisions.sh` records any resolved asks in `specs/049-first/45-decisions.md`
And `scripts/autopilot-report.sh` writes the morning report
And the queue halts after `049-first` without starting `049-second`.

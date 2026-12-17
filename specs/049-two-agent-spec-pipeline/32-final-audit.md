# Final Audit — 049-two-agent-spec-pipeline

## Incomplete
- None. All 6 tasks in `10-tasks.md` are implemented and verified by acceptance tests (`AC-049-01`..`AC-049-26`), unit tests, and all 12 Self-CI gate scripts.

## Assumed without checking
- Older historical spec test suites in `scripts/tests/ac-031-*.bats`, `ac-037-*.bats`, `ac-038-*.bats`, `ac-046-*.bats`, and `ac-047-*.bats` that assert the pre-049 5-agent roster (`spec-pipeline`, `spec-verifier`, `spec-pr-opener`) were not all individually executed in this pass beyond the 12 core regression suites (`antigravity.bats`, `check-model-env.bats`, `model-env.vars.bats`, `model-env.selftest.bats`, `check-governance.bats`, `check-stop-and-ask-matrix.bats`, `check-remediation-budget.bats`, `check-post-pr-ci-loop.bats`, `check-orchestration.bats`, `check-skills.bats`, `check-no-hardcoded-secrets.bats`, `check-scenario-traceability.bats`). Resolved/noted in `30-report.md`.

## Not exercised
- Live GitHub PR creation (`gh pr create --draft`) and live `gh pr checks --watch` against a remote GitHub repository (exercised hermetically via `--dry-run` and stubbed local bare remotes in `scripts/tests/open-spec-pr.bats` and `scripts/tests/run-spec-build.bats`, because the Builder never pushes or opens PRs).
- `scripts/model-env.runtime-check.sh` against a live `opencode` binary (CI downloads the pinned binary in Self CI).

# 32 — Final audit (spec 054)

## Incomplete

- Tests for AC-054-01..26 not yet written; implementation not started.
- `resolve_test_cmd` not yet in `scripts/run-spec-build.sh`.
- `SPEC_*_CMD` overrides still use direct invocation in several call sites.
- `tests` gate still uses the retired `bats scripts/tests` default.
- Docs (`docs/spec-pipeline/builder.md`, `commands/build.md`, `docs/changes/051-goal-driven-development.md`) not yet updated.

## Assumed without checking

- `scripts/run-spec-build.sh` can be sourced without executing `main` (needs a source guard added in Task 1).
- `bats` is available on the test environment PATH; tests will build hermetic PATH fixtures for the with/without-bats cases.

## Not exercised

- Full `bats scripts/tests` suite has not been run yet for this change.
- `scripts/check-code-principles.sh`, `scripts/check-scenario-traceability.sh --spec 054-child-test-command`, `scripts/check-no-hardcoded-secrets.sh`, and `scripts/check-audit-trail.sh 054-child-test-command` have not been run yet.

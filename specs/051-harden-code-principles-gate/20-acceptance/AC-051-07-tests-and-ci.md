# AC-051-07: Test suite updates and Self CI verification

## AC-051-22 — Selftest, bats, and blame suites pass with promoted rules and exemptions
Given the updated `scripts/check-code-principles.selftest.sh`, `scripts/tests/check-code-principles.bats`, `scripts/tests/check-code-principles-clean-code.bats`, and `scripts/tests/check-code-principles-blame.sh`
When `bash scripts/check-code-principles.selftest.sh`, `make test-scripts`, and `bash scripts/tests/check-code-principles-blame.sh` run
Then all three commands exit with status 0

## AC-051-23 — Gate consistency, bats-assertions, and scenario traceability pass
Given the updated scripts, tests, and `specs/051-harden-code-principles-gate/20-acceptance/` scenarios
When `bash scripts/check-gate-consistency.sh`, `bash scripts/check-bats-assertions.sh`, and `bash scripts/check-scenario-traceability.sh --spec 051-harden-code-principles-gate` run
Then all three commands exit with status 0

## AC-051-24 — Shell syntax check and repository validation pass
Given the repository with all spec 049 changes applied
When `bash -n` runs on all `scripts/*.sh` files and `make validate-all` runs
Then both checks exit with status 0

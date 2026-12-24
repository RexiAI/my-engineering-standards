# AC-054: Resolve the test command

## AC-054-01 — `SPEC_TEST_CMD` override wins over detection
Given a fixture repo whose root contains `go.mod`
And `SPEC_TEST_CMD` is set to `custom-runner --strict`
When `resolve_test_cmd` runs in that repo root
Then stdout is exactly `custom-runner --strict`
And the exit status is 0
And `go.mod` is not consulted

## AC-054-02 — `scripts/tests` with `bats` resolves to bats
Given a fixture repo root with a `scripts/tests` directory
And `bats` is executable on PATH
When `resolve_test_cmd` runs
Then stdout is exactly `bats scripts/tests`
And the exit status is 0

## AC-054-03 — `scripts/tests` without `bats` falls through
Given a fixture repo root with a `scripts/tests` directory and a `package.json` defining a `test` script
And `bats` is not executable on PATH
When `resolve_test_cmd` runs
Then stdout is exactly `npm test`
And the exit status is 0

## AC-054-04 — `package.json` with `test` resolves to `npm test`
Given a fixture repo root with a `package.json` whose `scripts.test` is `vitest run` and with no `scripts["test:e2e"]`
When `resolve_test_cmd` runs
Then stdout is exactly `npm test`
And the exit status is 0

## AC-054-05 — `package.json` with `test` and `test:e2e` runs both
Given a fixture repo root with a `package.json` whose `scripts.test` and `scripts["test:e2e"]` are both defined
When `resolve_test_cmd` runs
Then stdout is exactly `npm test && npm run test:e2e`
And the exit status is 0

## AC-054-06 — `package.json` without a `test` script is not a match
Given a fixture repo root whose only marker is a `package.json` with no `scripts.test` entry
When `resolve_test_cmd` runs
Then stdout does not contain `npm test`
And the exit status is non-zero
And stderr contains `tests: no test command detected; set SPEC_TEST_CMD`

## AC-054-07 — `pom.xml` resolves to Maven
Given a fixture repo root containing `pom.xml` and no higher-precedence marker
When `resolve_test_cmd` runs
Then stdout is exactly `mvn -q test`
And the exit status is 0

## AC-054-08 — `build.gradle` resolves to Gradle wrapper
Given a fixture repo root containing `build.gradle` and no higher-precedence marker
When `resolve_test_cmd` runs
Then stdout is exactly `./gradlew test`
And the exit status is 0

## AC-054-09 — `build.gradle.kts` resolves to Gradle wrapper
Given a fixture repo root containing `build.gradle.kts` and no higher-precedence marker
When `resolve_test_cmd` runs
Then stdout is exactly `./gradlew test`
And the exit status is 0

## AC-054-10 — `go.mod` resolves to go test
Given a fixture repo root containing `go.mod` and no higher-precedence marker
When `resolve_test_cmd` runs
Then stdout is exactly `go test ./...`
And the exit status is 0

## AC-054-11 — `pyproject.toml` resolves to pytest
Given a fixture repo root containing `pyproject.toml` and no higher-precedence marker
When `resolve_test_cmd` runs
Then stdout is exactly `pytest`
And the exit status is 0

## AC-054-12 — `pytest.ini` resolves to pytest
Given a fixture repo root containing `pytest.ini` and no higher-precedence marker
When `resolve_test_cmd` runs
Then stdout is exactly `pytest`
And the exit status is 0

## AC-054-13 — `Cargo.toml` resolves to cargo test
Given a fixture repo root containing `Cargo.toml` and no higher-precedence marker
When `resolve_test_cmd` runs
Then stdout is exactly `cargo test`
And the exit status is 0

## AC-054-14 — first match wins by rule order
Given one fixture repo root containing both `pom.xml` and `go.mod`
And another fixture repo root containing both `package.json` (with a `test` script) and `go.mod`
When `resolve_test_cmd` runs in each repo root
Then the first repo resolves to `mvn -q test`
And the second repo resolves to `npm test`

## AC-054-15 — empty repo fails with the explicit message
Given an empty fixture repo root with no marker files and `SPEC_TEST_CMD` unset
When `resolve_test_cmd` runs
Then the exit status is non-zero
And stderr contains exactly `tests: no test command detected; set SPEC_TEST_CMD`
And stdout does not contain `bats`

## AC-054-16 — this repository still resolves to bats
Given this repository root and `bats` executable on PATH
And `SPEC_TEST_CMD` unset
When `resolve_test_cmd` runs
Then stdout is exactly `bats scripts/tests`
And the exit status is 0

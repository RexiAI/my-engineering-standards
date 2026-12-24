#!/usr/bin/env bats
# ac-054-resolve-test-cmd.bats — acceptance tests for spec 054 Task 1
# (specs/054-child-test-command/20-acceptance/AC-054-resolve-test-cmd.md).
# resolve_test_cmd is pure: it reads cwd markers plus SPEC_TEST_CMD and prints
# one exact command string (or the explicit no-detection error to stderr).

load test_helper
bats_require_minimum_version 1.5.0

SCRIPT="$REPO_ROOT/scripts/run-spec-build.sh"
FIXTURES="$REPO_ROOT/scripts/tests/fixtures"
BASH_BIN="$(command -v bash)"
NO_DETECT_MSG='tests: no test command detected; set SPEC_TEST_CMD'

setup() {
  setup_tmpdir
  WORK="$BATS_TEST_TMPDIR/repos"
  mkdir -p "$WORK"
  TOOL_BIN="$BATS_TEST_TMPDIR/tools"
  mkdir -p "$TOOL_BIN"
  local tool path
  for tool in bash dirname tr grep sed awk cat head tail sort wc; do
    path="$(command -v "$tool" 2>/dev/null || true)"
    [ -n "$path" ] || continue
    ln -sf "$path" "$TOOL_BIN/$tool"
  done
  NO_BATS_PATH="$TOOL_BIN"
  WITH_BATS_BIN="$BATS_TEST_TMPDIR/with-bats"
  mkdir -p "$WITH_BATS_BIN"
  printf '#!/usr/bin/env bash\nexit 0\n' > "$WITH_BATS_BIN/bats"
  chmod +x "$WITH_BATS_BIN/bats"
  WITH_BATS_PATH="$WITH_BATS_BIN:$TOOL_BIN"
}

teardown() {
  teardown_tmpdir
}

fixture_repo() { # fixture_repo <fixture-name> — copy a committed fixture to a temp repo root
  local name="$1"
  cp -R "$FIXTURES/$name" "$WORK/$name"
  printf '%s' "$WORK/$name"
}

call_resolve() { # call_resolve <path> <repo> [VAR=VAL...]
  local path="$1" repo="$2"
  shift 2
  run --separate-stderr env -u SPEC_TEST_CMD PATH="$path" "$@" \
    "$BASH_BIN" -c 'source "$1"; cd "$2" || exit 97; resolve_test_cmd' \
    _ "$SCRIPT" "$repo"
}

@test "AC-054-01 — SPEC_TEST_CMD override wins over detection" {
  local repo
  repo="$(fixture_repo go-mod)"
  call_resolve "$WITH_BATS_PATH" "$repo" SPEC_TEST_CMD='custom-runner --strict'
  [ "$status" -eq 0 ]
  [ "$output" = 'custom-runner --strict' ]
  [[ "$output" != *'go test'* ]]
}

@test "AC-054-02 — scripts/tests with bats resolves to bats" {
  local repo
  repo="$(fixture_repo scripts-tests)"
  call_resolve "$WITH_BATS_PATH" "$repo"
  [ "$status" -eq 0 ]
  [ "$output" = 'bats scripts/tests' ]
}

@test "AC-054-03 — scripts/tests without bats falls through" {
  local repo
  repo="$(fixture_repo scripts-tests-fallback)"
  call_resolve "$NO_BATS_PATH" "$repo"
  [ "$status" -eq 0 ]
  [ "$output" = 'npm test' ]
}

@test "AC-054-04 — package.json with test resolves to npm test" {
  local repo
  repo="$(fixture_repo package-test)"
  call_resolve "$NO_BATS_PATH" "$repo"
  [ "$status" -eq 0 ]
  [ "$output" = 'npm test' ]
}

@test "AC-054-05 — package.json with test and test:e2e runs both" {
  local repo
  repo="$(fixture_repo package-test-e2e)"
  call_resolve "$NO_BATS_PATH" "$repo"
  [ "$status" -eq 0 ]
  [ "$output" = 'npm test && npm run test:e2e' ]
}

@test "AC-054-06 — package.json without a test script is not a match" {
  local repo
  repo="$(fixture_repo package-no-test)"
  call_resolve "$NO_BATS_PATH" "$repo"
  [ "$status" -ne 0 ]
  [[ "$output" != *'npm test'* ]]
  printf '%s\n' "$stderr" | grep -qxF "$NO_DETECT_MSG"
}

@test "AC-054-07 — pom.xml resolves to Maven" {
  local repo
  repo="$(fixture_repo maven)"
  call_resolve "$WITH_BATS_PATH" "$repo"
  [ "$status" -eq 0 ]
  [ "$output" = 'mvn -q test' ]
}

@test "AC-054-08 — build.gradle resolves to Gradle wrapper" {
  local repo
  repo="$(fixture_repo gradle)"
  call_resolve "$WITH_BATS_PATH" "$repo"
  [ "$status" -eq 0 ]
  [ "$output" = './gradlew test' ]
}

@test "AC-054-09 — build.gradle.kts resolves to Gradle wrapper" {
  local repo
  repo="$(fixture_repo gradle-kts)"
  call_resolve "$WITH_BATS_PATH" "$repo"
  [ "$status" -eq 0 ]
  [ "$output" = './gradlew test' ]
}

@test "AC-054-10 — go.mod resolves to go test" {
  local repo
  repo="$(fixture_repo go-mod)"
  call_resolve "$WITH_BATS_PATH" "$repo"
  [ "$status" -eq 0 ]
  [ "$output" = 'go test ./...' ]
}

@test "AC-054-11 — pyproject.toml resolves to pytest" {
  local repo
  repo="$(fixture_repo pyproject)"
  call_resolve "$WITH_BATS_PATH" "$repo"
  [ "$status" -eq 0 ]
  [ "$output" = 'pytest' ]
}

@test "AC-054-12 — pytest.ini resolves to pytest" {
  local repo
  repo="$(fixture_repo pytest-ini)"
  call_resolve "$WITH_BATS_PATH" "$repo"
  [ "$status" -eq 0 ]
  [ "$output" = 'pytest' ]
}

@test "AC-054-13 — Cargo.toml resolves to cargo test" {
  local repo
  repo="$(fixture_repo cargo)"
  call_resolve "$WITH_BATS_PATH" "$repo"
  [ "$status" -eq 0 ]
  [ "$output" = 'cargo test' ]
}

@test "AC-054-14 — first match wins by rule order" {
  local pom_go pkg_go
  pom_go="$(fixture_repo precedence-pom-go)"
  pkg_go="$(fixture_repo precedence-package-go)"
  call_resolve "$WITH_BATS_PATH" "$pom_go"
  [ "$status" -eq 0 ]
  [ "$output" = 'mvn -q test' ]
  call_resolve "$WITH_BATS_PATH" "$pkg_go"
  [ "$status" -eq 0 ]
  [ "$output" = 'npm test' ]
}

@test "AC-054-15 — empty repo fails with the explicit message" {
  local repo
  repo="$(fixture_repo empty)"
  call_resolve "$WITH_BATS_PATH" "$repo"
  [ "$status" -ne 0 ]
  printf '%s\n' "$stderr" | grep -qxF "$NO_DETECT_MSG"
  [[ "$output" != *'bats'* ]]
}

@test "AC-054-16 — this repository still resolves to bats" {
  call_resolve "$WITH_BATS_PATH" "$REPO_ROOT"
  [ "$status" -eq 0 ]
  [ "$output" = 'bats scripts/tests' ]
}

@test "unit: resolve_test_cmd is a defined function and an empty override falls through" {
  local repo
  repo="$(fixture_repo package-test)"
  call_resolve "$NO_BATS_PATH" "$repo" SPEC_TEST_CMD=''
  [ "$status" -eq 0 ]
  [ "$output" = 'npm test' ]
}

@test "unit: compact package.json without whitespace still resolves npm test" {
  local repo
  repo="$WORK/compact-package"
  mkdir -p "$repo"
  printf '{"name":"compact","scripts":{"test":"vitest run"}}\n' > "$repo/package.json"
  call_resolve "$NO_BATS_PATH" "$repo"
  [ "$status" -eq 0 ]
  [ "$output" = 'npm test' ]
}

@test "unit: package_has_script does not confuse test with test:e2e or pretest" {
  local repo
  repo="$WORK/tricky-package"
  mkdir -p "$repo"
  printf '{"scripts":{"pretest":"echo pre","test:unit":"echo unit"}}\n' > "$repo/package.json"
  call_resolve "$NO_BATS_PATH" "$repo"
  [ "$status" -ne 0 ]
  printf '%s\n' "$stderr" | grep -qxF "$NO_DETECT_MSG"
}

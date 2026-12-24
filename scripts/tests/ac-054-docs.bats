#!/usr/bin/env bats
# ac-054-docs.bats — acceptance tests for spec 054 Task 4
# (specs/054-child-test-command/20-acceptance/AC-054-docs.md).
# The tests gate resolution is documented in the builder stage doc, the /build
# gate list, and the archived 051 gate heading no longer quotes the retired default.

load test_helper
bats_require_minimum_version 1.5.0

BUILDER_DOC="$REPO_ROOT/docs/spec-pipeline/builder.md"
BUILD_CMD="$REPO_ROOT/commands/build.md"
ARCHIVE_051="$REPO_ROOT/docs/changes/051-goal-driven-development.md"

setup() {
  setup_tmpdir
}

teardown() {
  teardown_tmpdir
}

@test "AC-054-24 — builder stage doc documents tests gate resolution" {
  local section flat marker pos prev=0
  section="$(md_section "$BUILDER_DOC" '## Tests gate')"
  [ -n "$section" ]
  flat="$(tr '\n' ' ' <<< "$section" | tr -s ' ')"
  [[ "$flat" == *'resolve_test_cmd'* ]]
  [[ "$flat" == *'tests: no test command detected; set SPEC_TEST_CMD'* ]]
  [[ "$flat" == *'SPEC_TEST_CMD'* ]]
  [[ "$flat" == *'bash -c'* ]]
  [[ "$flat" == *'bats scripts/tests'* ]]
  [[ "$flat" == *'npm test && npm run test:e2e'* ]]
  [[ "$flat" == *'mvn -q test'* ]]
  [[ "$flat" == *'./gradlew test'* ]]
  [[ "$flat" == *'go test ./...'* ]]
  [[ "$flat" == *'pytest'* ]]
  [[ "$flat" == *'cargo test'* ]]
  for marker in 'scripts/tests' 'package.json' 'pom.xml' 'build.gradle' 'go.mod' 'pyproject.toml' 'pytest.ini' 'Cargo.toml'; do
    pos="$(printf '%s\n' "$flat" | grep -boF "$marker" | head -1 | cut -d: -f1)"
    [ -n "$pos" ] || {
      echo "builder.md Tests gate section missing rule marker: $marker" >&2
      return 1
    }
    [ "$pos" -gt "$prev" ] || {
      echo "builder.md Tests gate rules out of order at: $marker" >&2
      return 1
    }
    prev="$pos"
  done
}

@test "AC-054-25 — build command gate list includes the tests gate" {
  local gates
  gates="$(md_section "$BUILD_CMD" '# Gates')"
  [ -n "$gates" ]
  printf '%s\n' "$gates" | grep -qF '`tests`'
  printf '%s\n' "$gates" | grep -qF 'scripts/run-spec-build.sh'
  printf '%s\n' "$gates" | grep -qF 'SPEC_TEST_CMD'
}

@test "AC-054-26 — archived 051 gate heading no longer quotes the retired default" {
  ! grep -qF '`SPEC_TEST_CMD` (`bats scripts/tests`)' "$ARCHIVE_051"
  local heading
  heading="$(grep -m1 '^### `tests`' "$ARCHIVE_051")"
  [ -n "$heading" ]
  [[ "$heading" == *'resolved test command'* ]]
  [[ "$heading" != *'bats scripts/tests'* ]]
}

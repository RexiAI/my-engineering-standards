#!/usr/bin/env bats
# ac-054-shell-evaluated-overrides.bats — acceptance tests for spec 054 Task 2
# (specs/054-child-test-command/20-acceptance/AC-054-shell-evaluated-overrides.md).
# Every SPEC_*_CMD override is a shell command string executed through bash -c,
# with driver-supplied arguments appended shell-quoted.

load test_helper
bats_require_minimum_version 1.5.0

SCRIPT="$REPO_ROOT/scripts/run-spec-build.sh"
BASH_BIN="$(command -v bash)"
OVERRIDE_VARS=(
  SPEC_JUDGMENT_CMD
  SPEC_SPECIFIER_CMD
  SPEC_BUILDER_CMD
  SPEC_TEST_CMD
  SPEC_TRACEABILITY_CMD
  SPEC_PRINCIPLES_CMD
  SPEC_SECRETS_CMD
  SPEC_AUDIT_CMD
  SPEC_GOAL_CONTRACT_CMD
  SPEC_RISK_CMD
  SPEC_MUTATION_CMD
  SPEC_PR_CMD
  SPEC_CI_CHECK_CMD
  SPEC_DEPLOY_CMD
)

setup() {
  setup_tmpdir
  WORK="$BATS_TEST_TMPDIR/work"
  mkdir -p "$WORK"
}

teardown() {
  teardown_tmpdir
}

run_tests_gate() { # run_tests_gate <repo> <out_file> [VAR=VAL...]
  local repo="$1" out="$2"
  shift 2
  run env -u SPEC_TEST_CMD "$@" "$BASH_BIN" -c '
    source "$1" || exit 90
    cd "$2" || exit 91
    run_one_local_gate 054-sample tests "$3"
  ' _ "$SCRIPT" "$repo" "$out"
}

run_local_gates_subset_capture() { # run_local_gates_subset_capture <repo> <out_prefix> [VAR=VAL...]
  local repo="$1" prefix="$2"
  shift 2
  env -u SPEC_TEST_CMD "$@" "$BASH_BIN" -c '
    source "$1" || exit 90
    cd "$2" || exit 91
    rc=0
    run_local_gates_subset 054-sample secrets goal-contract || rc=$?
    printf "rc=%s\n" "$rc"
    printf "failed=%s\n" "${FAILED_GATES[*]}"
    printf "evidence=%s\n" "${FAILED_EVIDENCE}"
  ' _ "$SCRIPT" "$repo" > "$prefix"
}

@test "AC-054-17 — failing && override fails the tests gate" {
  local out="$WORK/out.txt"
  run_tests_gate "$WORK" "$out" SPEC_TEST_CMD='true && false'
  [ "$status" -ne 0 ]
}

@test "AC-054-18 — passing && override passes the tests gate" {
  local out="$WORK/out.txt"
  run_tests_gate "$WORK" "$out" SPEC_TEST_CMD='true && true'
  [ "$status" -eq 0 ]
}

@test "AC-054-19 — pipes and quoted arguments behave as written" {
  local out="$WORK/out.txt"
  run_tests_gate "$WORK" "$out" SPEC_TEST_CMD='echo "a b" | grep -q "a b"'
  [ "$status" -eq 0 ]
  grep -qF 'a b' "$out"
}

@test "AC-054-20 — every override is shell-evaluated" {
  local captured="$WORK/gates.txt"
  run_local_gates_subset_capture "$WORK" "$captured" \
    SPEC_SECRETS_CMD='true && false' \
    SPEC_GOAL_CONTRACT_CMD='true && true'
  grep -q '^rc=1$' "$captured"
  grep -q '^failed=secrets$' "$captured"
  grep -qF '[secrets]' "$captured"

  local var
  for var in "${OVERRIDE_VARS[@]}"; do
    grep -qF "$var" "$SCRIPT" || {
      echo "run-spec-build.sh never reads $var" >&2
      return 1
    }
    if grep -nE "(^|[;&|)][[:space:]]*)\"?\\\$\\{?${var}" "$SCRIPT"; then
      echo "direct command expansion remains for $var" >&2
      return 1
    fi
  done
  ! grep -nE '(^|[;&|)][[:space:]]*)"?\$\{?[A-Za-z_][A-Za-z0-9_]*_cmd' "$SCRIPT"
  grep -qF 'bash -c' "$SCRIPT"
}

@test "AC-054-20 — a bare executable path override still receives driver arguments" {
  local stub="$WORK/trace-stub.sh"
  local log="$WORK/trace-args.log"
  local out="$WORK/trace-out.txt"
  cat > "$stub" <<EOF
#!/usr/bin/env bash
printf '%s\n' "\$@" > "$log"
exit 0
EOF
  chmod +x "$stub"
  run env SPEC_TRACEABILITY_CMD="$stub" "$BASH_BIN" -c '
    source "$1" || exit 90
    cd "$2" || exit 91
    run_one_local_gate 054-sample traceability "$3"
  ' _ "$SCRIPT" "$WORK" "$out"
  [ "$status" -eq 0 ]
  [ "$(sed -n '1p' "$log")" = '--spec' ]
  [ "$(sed -n '2p' "$log")" = '054-sample' ]
}

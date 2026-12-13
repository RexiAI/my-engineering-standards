#!/usr/bin/env bats
# run-mutation.bats — unit suite for the tier/risk/evidence contract of
# scripts/run-mutation.sh (spec 047 Task 3). Hermetic: a stub `npx` stands in for
# the mutation tool and writes the JSON report the script reads.

load test_helper
bats_require_minimum_version 1.5.0

SCRIPT="$REPO_ROOT/scripts/run-mutation.sh"

setup() {
  setup_tmpdir
  PROJ="$TMPDIR_HELPER/proj"
  BIN="$TMPDIR_HELPER/bin"
  MARKER="$TMPDIR_HELPER/npx-called"
  mkdir -p "$PROJ/reports/mutation" "$BIN"
  printf 'export default {}\n' > "$PROJ/stryker.config.mjs"
  cat > "$BIN/npx" <<'STUB'
#!/usr/bin/env bash
: > "$MUTATION_STUB_MARKER"
mkdir -p reports/mutation
node - "$MUTATION_STUB_KILLED" "$MUTATION_STUB_SURVIVED" > reports/mutation/mutation.json <<'NODE'
const [k, s] = process.argv.slice(2).map(Number);
const mutants = [];
for (let i = 0; i < k; i += 1) mutants.push({ status: 'Killed' });
for (let i = 0; i < s; i += 1) mutants.push({ status: 'Survived' });
console.log(JSON.stringify({ files: { 'a.js': { mutants } } }));
NODE
exit 0
STUB
  chmod +x "$BIN/npx"
  export PATH="$BIN:$PATH"
  export MUTATION_STUB_MARKER="$MARKER"
  export MUTATION_STUB_KILLED=8
  export MUTATION_STUB_SURVIVED=2
}

teardown() { teardown_tmpdir; }

run_mutation() {
  run env MUTATION_STUB_MARKER="$MARKER" \
      MUTATION_STUB_KILLED="$MUTATION_STUB_KILLED" \
      MUTATION_STUB_SURVIVED="$MUTATION_STUB_SURVIVED" \
      bash -c 'cd "$1" && shift && exec bash "$@"' _ "$PROJ" "$SCRIPT" "$@"
}

@test "unit — --tier mvp plus the default risk skips without invoking the tool" {
  run_mutation --all --tier mvp --evidence "$PROJ/30-report.md"
  assert_exit_code 0 "$status"
  [[ "$output" == *"skipped (tier: mvp"* ]]
  [ ! -f "$MARKER" ]
  grep -q 'skipped (tier: mvp)' "$PROJ/30-report.md"
  grep -q '^verdict: SKIP$' "$PROJ/30-report.md"
}

@test "unit — --tier mvp --risk high runs the scoped pass" {
  run_mutation --all --tier mvp --risk high --evidence "$PROJ/30-report.md"
  assert_exit_code 0 "$status"
  [ -f "$MARKER" ]
  grep -q '^verdict: PASS$' "$PROJ/30-report.md"
}

@test "unit — an unknown tier runs and is never recorded as a skip" {
  run_mutation --all --tier unknown --evidence "$PROJ/30-report.md"
  [ -f "$MARKER" ]
  ! grep -q 'skipped' "$PROJ/30-report.md"
  grep -q '^verdict: PASS$' "$PROJ/30-report.md"
}

@test "unit — a production and a multi-service tier both run" {
  run_mutation --all --tier production --evidence "$PROJ/prod.md"
  [ -f "$MARKER" ]
  grep -q '^verdict: PASS$' "$PROJ/prod.md"
  rm -f "$MARKER"
  run_mutation --all --tier multi-service --evidence "$PROJ/multi.md"
  [ -f "$MARKER" ]
  grep -q '^verdict: PASS$' "$PROJ/multi.md"
}

@test "unit — a failing score preserves exit 1 and writes verdict FAIL" {
  export MUTATION_STUB_KILLED=5
  export MUTATION_STUB_SURVIVED=5
  run_mutation --all --tier production --evidence "$PROJ/30-report.md"
  assert_exit_code 1 "$status"
  local block
  block="$(cat "$PROJ/30-report.md")"
  [[ "$block" == *"## Mutation testing"* ]]
  [[ "$block" == *"command:"* ]]
  [[ "$block" == *"exit: 1"* ]]
  [[ "$block" == *"at: "* ]]
  [[ "$block" == *"score_covered: 50"* ]]
  [[ "$block" == *"score_including_no_coverage: 50"* ]]
  [[ "$block" == *"threshold: 80"* ]]
  [[ "$block" == *"verdict: FAIL"* ]]
}

@test "unit — the default threshold is 80 and the default budget is 900" {
  run_mutation --all --tier production
  assert_exit_code 0 "$status"
  [[ "$output" == *"budget=900s"* ]]
  [[ "$output" == *"threshold=80%"* ]]
}

@test "unit — invalid tier or risk is a usage failure (exit 3), never a skip" {
  run_mutation --all --tier nonsense
  assert_exit_code 3 "$status"
  run_mutation --all --risk nonsense
  assert_exit_code 3 "$status"
}

@test "unit — an existing flag keeps working (--threshold overrides the score bar)" {
  export MUTATION_STUB_KILLED=5
  export MUTATION_STUB_SURVIVED=5
  run_mutation --all --tier production --threshold 40
  assert_exit_code 0 "$status"
}

#!/usr/bin/env bats
# ac-047-mutation.bats — acceptance tests for spec 047 Task 3
# (specs/047-retire-extra-pipeline-agents/20-acceptance/AC-047-mutation-evidence.md).
# The mutation evidence is produced by scripts/run-mutation.sh, never an agent.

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

@test "AC-047-12 — mvp plus standard records a skip and does not run the tool" {
  run_mutation --all --tier mvp --risk standard --evidence "$PROJ/30-report.md"
  assert_exit_code 0 "$status"
  grep -q 'skipped (tier: mvp)' "$PROJ/30-report.md"
  [ ! -f "$MARKER" ]
  # a high-risk diff is never skipped on a low tier
  run_mutation --all --tier mvp --risk high --evidence "$PROJ/30-report.md"
  [ -f "$MARKER" ]
}

@test "AC-047-13 — mutation runs on every higher or unknown tier" {
  local tier
  for tier in production multi-service unknown; do
    rm -f "$MARKER" "$PROJ/$tier.md"
    run_mutation --all --tier "$tier" --evidence "$PROJ/$tier.md"
    [ -f "$MARKER" ] || { echo "tier $tier did not invoke the tool" >&2; return 1; }
    ! grep -q 'verdict: SKIP' "$PROJ/$tier.md" || {
      echo "tier $tier was recorded as a skip" >&2
      return 1
    }
  done
  # no --risk passed: mvp still skips, proving the default is standard
  rm -f "$MARKER"
  run_mutation --all --tier mvp --evidence "$PROJ/default.md"
  [ ! -f "$MARKER" ]
}

@test "AC-047-14 — the evidence block is complete and the exit code is preserved" {
  export MUTATION_STUB_KILLED=3
  export MUTATION_STUB_SURVIVED=7
  run_mutation --all --tier production --evidence "$PROJ/30-report.md"
  assert_exit_code 1 "$status"
  local block
  block="$(cat "$PROJ/30-report.md")"
  [[ "$block" == *"## Mutation testing"* ]]
  [[ "$block" == *"command:"* ]]
  [[ "$block" == *"exit: 1"* ]]
  [[ "$block" == *"at: "* ]]
  [[ "$block" == *"score_covered: 30"* ]]
  [[ "$block" == *"score_including_no_coverage: 30"* ]]
  [[ "$block" == *"threshold: 80"* ]]
  [[ "$block" == *"verdict: FAIL"* ]]
  # the script is the only writer: write_evidence exists only in the script
  [ "$(grep -rl 'write_evidence()' "$REPO_ROOT/agents" "$REPO_ROOT/commands" "$REPO_ROOT/.agents/skills" 2>/dev/null | wc -l | tr -d ' ')" -eq 0 ]
  grep -q 'write_evidence()' "$SCRIPT"
}

@test "AC-047-15 — defaults and the single entry point are unchanged" {
  grep -q 'BUDGET="${MUTATION_BUDGET_SECONDS:-900}"' "$SCRIPT"
  grep -q 'THRESHOLD="${MUTATION_THRESHOLD:-80}"' "$SCRIPT"
  # stryker appears only in the script, its tests, and docs
  local hits
  hits="$(grep -rli 'stryker' "$REPO_ROOT/agents" "$REPO_ROOT/commands" "$REPO_ROOT/.agents/skills" 2>/dev/null || true)"
  [ -z "$hits" ] || { echo "stryker cited outside script/docs: $hits" >&2; return 1; }
  # exactly one mutation entry point
  [ "$(find "$REPO_ROOT/scripts" -maxdepth 1 -name 'run-mutation*.sh' | wc -l | tr -d ' ')" -eq 1 ]
  grep -q 'scripts/run-mutation.sh' "$REPO_ROOT/docs/spec-pipeline/mutation-runner.md"
  ! grep -rq 'Mutation Runner\|spec-mutation-runner' "$REPO_ROOT/docs/spec-pipeline/audit-contract.md"
}

#!/usr/bin/env bats
# ac-053-mutation-mutate-list.bats — spec 053: diff mode scopes Stryker with an
# explicit `--mutate` list (Stryker 10.x has no `--since`). Hermetic: a stub
# `npx` rejects every option outside run/--mutate/--incremental/--incrementalFile.

load test_helper
bats_require_minimum_version 1.5.0

SCRIPT="$REPO_ROOT/scripts/run-mutation.sh"

setup() {
  setup_tmpdir
  PROJ="$TMPDIR_HELPER/proj"
  BIN="$TMPDIR_HELPER/bin"
  ARGV="$TMPDIR_HELPER/argv"
  mkdir -p "$PROJ" "$BIN"
  cat > "$PROJ/stryker.config.mjs" <<'CFG'
export default { mutate: ['src/**/*.ts'] };
CFG
  cat > "$BIN/npx" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$*" > "$MUTATION_STUB_ARGV"
shift # stryker
for arg in "$@"; do
  case "$arg" in
    run|--mutate|--incremental|--incrementalFile) ;;
    --*) echo "error: unknown option '$arg'" >&2; exit 1 ;;
  esac
done
[ -z "${MUTATION_STUB_SLEEP:-}" ] || sleep "$MUTATION_STUB_SLEEP"
mkdir -p reports/mutation
printf '{"files":{"src/a.ts":{"mutants":[{"status":"Killed"},{"status":"Killed"}]}}}\n' > reports/mutation/mutation.json
exit 0
STUB
  chmod +x "$BIN/npx"
  export PATH="$BIN:$PATH"
  export MUTATION_STUB_ARGV="$ARGV"
  git -C "$PROJ" init -q -b main
  git -C "$PROJ" config user.email t@example.com
  git -C "$PROJ" config user.name t
  mkdir -p "$PROJ/src" "$PROJ/scripts"
  : > "$PROJ/.gitkeep"
  git -C "$PROJ" add -A
  git -C "$PROJ" commit -q -m base
  BASE_REF="$(git -C "$PROJ" rev-parse HEAD)"
}

teardown() { teardown_tmpdir; }

change() { # change <path>...
  local f
  for f in "$@"; do
    mkdir -p "$PROJ/$(dirname "$f")"
    echo "x" > "$PROJ/$f"
  done
  git -C "$PROJ" add -A
}

run_mutation() {
  run env MUTATION_STUB_ARGV="$ARGV" MUTATION_STUB_SLEEP="${MUTATION_STUB_SLEEP:-}" \
      bash -c 'cd "$1" && shift && exec bash "$@"' _ "$PROJ" "$SCRIPT" "$@"
}

@test "AC-053-01 — changed source files become the --mutate list" {
  change src/a.ts src/b.ts
  run_mutation --base "$BASE_REF" --tier production
  [ "$status" -eq 0 ] || [ "$status" -eq 1 ]
  grep -q -- '--mutate src/a.ts,src/b.ts' "$ARGV"
  ! grep -q -- '--since' "$ARGV"
}

@test "AC-053-02 — changed files outside mutate globs are dropped" {
  change src/a.ts README.md scripts/x.sh
  run_mutation --base "$BASE_REF" --tier production
  [ "$status" -ne 3 ]
  grep -q -- '--mutate src/a.ts ' "$ARGV"
}

@test "AC-053-03 — test files are never mutated" {
  change src/a.ts src/a.spec.ts
  run_mutation --base "$BASE_REF" --tier production
  [ "$status" -ne 3 ]
  grep -q -- '--mutate src/a.ts ' "$ARGV"
}

@test "AC-053-04 — no instrumentable changed file skips with exit 2" {
  change README.md src/a.test.ts
  run_mutation --base "$BASE_REF" --tier production --evidence "$PROJ/30-report.md"
  assert_exit_code 2 "$status"
  [ ! -f "$ARGV" ]
  grep -q '^## Mutation testing$' "$PROJ/30-report.md"
  grep -q '^verdict: SKIP$' "$PROJ/30-report.md"
}

@test "AC-053-05 — no changed files still skips with exit 2" {
  run_mutation --base "$BASE_REF" --tier production --evidence "$PROJ/30-report.md"
  assert_exit_code 2 "$status"
  [ ! -f "$ARGV" ]
  grep -q '^verdict: SKIP$' "$PROJ/30-report.md"
}

@test "AC-053-06 — incremental cache is still used" {
  change src/a.ts
  run_mutation --base "$BASE_REF" --tier production --incremental-file cache.json
  [ "$status" -ne 3 ]
  grep -q -- '--incremental --incrementalFile cache.json' "$ARGV"
}

@test "AC-053-07 — budget still enforced" {
  command -v timeout >/dev/null 2>&1 || command -v gtimeout >/dev/null 2>&1 || skip "no timeout(1)"
  change src/a.ts
  MUTATION_STUB_SLEEP=5 run_mutation --base "$BASE_REF" --tier production --budget 1
  assert_exit_code 124 "$status"
}

@test "AC-053-08 — unreadable mutate config is a tooling failure" {
  change src/a.ts
  printf 'throw new Error("boom");\n' > "$PROJ/stryker.config.mjs"
  run_mutation --base "$BASE_REF" --tier production
  assert_exit_code 3 "$status"
  [ ! -f "$ARGV" ]
  [[ "$output" == *"stryker.config.mjs"* ]]
}

@test "unit — missing mutate falls back to Stryker's default globs" {
  printf 'export default {};\n' > "$PROJ/stryker.config.mjs"
  change src/a.ts src/__tests__/t.ts lib/b.js README.md
  run_mutation --base "$BASE_REF" --tier production
  [ "$status" -ne 3 ]
  grep -q -- '--mutate lib/b.js,src/a.ts ' "$ARGV"
}

@test "unit — negated globs exclude and json/cjs configs load" {
  printf '{"mutate":["src/**/*.ts","!src/skip/**"]}\n' > "$PROJ/stryker.config.json"
  rm "$PROJ/stryker.config.mjs"
  change src/a.ts src/skip/c.ts
  run_mutation --base "$BASE_REF" --tier production
  [ "$status" -ne 3 ]
  grep -q -- '--mutate src/a.ts ' "$ARGV"
  rm "$PROJ/stryker.config.json"
  printf 'module.exports = { mutate: ["src/**/*.ts"] };\n' > "$PROJ/stryker.config.cjs"
  run_mutation --base "$BASE_REF" --tier production
  [ "$status" -ne 3 ]
}

@test "unit — --only keeps its --mutate shape and --all passes no --mutate" {
  run_mutation --only src/a.ts,src/b.ts --tier production
  grep -q -- '--mutate src/a.ts,src/b.ts ' "$ARGV"
  run_mutation --all --tier production
  ! grep -q -- '--mutate' "$ARGV"
}

@test "AC-053-09 — script header describes the --mutate list, no --since" {
  local header
  header="$(sed -n '1,/^set -euo/p' "$SCRIPT")"
  [[ "$header" != *"--since"* ]]
  [[ "$header" == *"--mutate"* ]]
  [[ "$header" == *"mutate"*"globs"* ]]
}

@test "AC-053-10 — TESTING.md and mutation-runner.md drop --since" {
  ! grep -n -- '--since' "$REPO_ROOT/docs/TESTING.md"
  ! grep -n -- '--since' "$REPO_ROOT/docs/spec-pipeline/mutation-runner.md"
  grep -q -- '--mutate' "$REPO_ROOT/docs/TESTING.md"
  grep -q -- '--mutate' "$REPO_ROOT/docs/spec-pipeline/mutation-runner.md"
}

@test "AC-053-11 — ADR 0028 amended, not rewritten" {
  local adr="$REPO_ROOT/docs/adr/0028-bounded-mutation-runs.md"
  local tail_note
  tail_note="$(tail -8 "$adr")"
  [[ "$tail_note" == *"spec 053"* ]]
  [[ "$tail_note" == *"--since"* ]]
  [[ "$tail_note" == *"--mutate"* ]]
  grep -q 'passes `--since <ref>`' "$adr"
}

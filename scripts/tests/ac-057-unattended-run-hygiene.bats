#!/usr/bin/env bats
# ac-057-unattended-run-hygiene.bats — acceptance tests for spec 057
# (specs/057-unattended-run-hygiene/20-acceptance/AC-057-*.md).

load test_helper
bats_require_minimum_version 1.5.0

SPECIFIER="$REPO_ROOT/agents/spec-specifier.md"
DRIVER="$REPO_ROOT/scripts/run-spec-build.sh"

setup() { setup_tmpdir; }
teardown() { teardown_tmpdir; }

# bash_perms — print "<key>=<value>" per permission.bash entry of the specifier
bash_perms() {
  awk '/^---$/{n++; next} n==1' "$SPECIFIER" \
    | awk '/^  bash:/{f=1;next} f && /^  [a-z]/{exit} f' \
    | sed -E 's/^ *"?([^":]*)"?: *(.*)$/\1=\2/'
}

@test "AC-057-01 — read-only commands are allowed, catch-all is ask" {
  local perms; perms="$(bash_perms)"
  local k
  for k in 'cat *' 'ls *' 'wc *' 'grep *' 'rg *' 'head *' 'sed -n *' 'git log*' 'git diff*' 'git show*'; do
    grep -qxF "$k=allow" <<< "$perms"
  done
  grep -qxF '*=ask' <<< "$perms"
}

@test "AC-057-02 — destructive commands are not allowed" {
  local perms; perms="$(bash_perms)"
  grep -qxF 'git push*=deny' <<< "$perms"
  local cmd key
  for cmd in 'rm -rf x' 'git push origin' 'git commit -m x' 'sed -i s/a/b/ f' 'mv a b' 'cp a b' 'tee f'; do
    while IFS= read -r key; do
      # shellcheck disable=SC2254
      case "$cmd" in $key) return 1 ;; esac
    done < <(grep '=allow$' <<< "$perms" | sed 's/=allow$//')
  done
}

@test "AC-057-03 — edits stay confined to specs" {
  local keys
  keys="$(awk '/^---$/{n++; next} n==1' "$SPECIFIER" | awk '/^  edit:/{f=1;next} f && /^  [a-z]/{exit} f')"
  [ "$(grep -c . <<< "$keys")" -eq 2 ]
  grep -qF '"specs/**": allow' <<< "$keys"
  grep -qF '"*": deny' <<< "$keys"
}

stage1_fixture() {
  WORK="$TMPDIR_HELPER/repo"
  STUBS="$TMPDIR_HELPER/stubs"
  CALL_LOG="$TMPDIR_HELPER/calls.log"
  mkdir -p "$WORK/specs/057-x" "$STUBS"
  echo "# informal" > "$WORK/specs/057-x/00-informal.md"
  printf '#!/usr/bin/env bash\necho "builder $*" >> "%s"\nexit 0\n' "$CALL_LOG" > "$STUBS/builder"
  printf '#!/usr/bin/env bash\nexit 0\n' > "$STUBS/ok"
  chmod +x "$STUBS/builder" "$STUBS/ok"
}

run_stage1() {
  run --separate-stderr env -u SPEC_FIX_EVIDENCE -u SPEC_FIX_PHASE -u SPEC_FIX_ROUND -u SPEC_FAILING_GATES \
    SPEC_JUDGMENT_CMD="$STUBS/ok" SPEC_BRIDGE_CMD="$STUBS/ok" \
    SPEC_SPECIFIER_CMD="$STUBS/specifier" SPEC_BUILDER_CMD="$STUBS/builder" \
    SPEC_TEST_CMD="$STUBS/ok" SPEC_TRACEABILITY_CMD="$STUBS/ok" SPEC_PRINCIPLES_CMD="$STUBS/ok" \
    SPEC_SECRETS_CMD="$STUBS/ok" SPEC_AUDIT_CMD="$STUBS/ok" SPEC_GOAL_CONTRACT_CMD="$STUBS/ok" \
    SPEC_MUTATION_CMD="$STUBS/ok" SPEC_PR_CMD="$STUBS/ok" SPEC_CI_CHECK_CMD="$STUBS/ok" \
    SPEC_DEPLOY_CMD="$STUBS/ok" SPEC_BUDGET_CMD="$STUBS/ok" \
    bash -c "cd '$WORK' && '$DRIVER' --autopilot 057-x"
}

@test "AC-057-04 — missing 10-tasks.md stops the driver" {
  stage1_fixture
  printf '#!/usr/bin/env bash\nexit 0\n' > "$STUBS/specifier"; chmod +x "$STUBS/specifier"
  run_stage1
  [ "$status" -ne 0 ]
  [[ "$stderr" == *"stage 1 (spec-specifier) ended without specs/057-x/10-tasks.md"* ]]
  [ ! -s "$CALL_LOG" ]
}

@test "AC-057-05 — present artifacts let the driver continue" {
  stage1_fixture
  cat > "$STUBS/specifier" <<'STUB'
#!/usr/bin/env bash
mkdir -p specs/057-x/20-acceptance
echo "# tasks" > specs/057-x/10-tasks.md
echo "## AC-057-01 — x" > specs/057-x/20-acceptance/AC-x.md
exit 0
STUB
  chmod +x "$STUBS/specifier"
  run_stage1
  [[ "$stderr" != *"ended without"* ]]
  grep -q '^builder ' "$CALL_LOG"
}

seed_archive_repo() {
  local repo="$1" report="$2" spec="$1/specs/057-z"
  mkdir -p "$spec/20-acceptance"
  echo "# informal" > "$spec/00-informal.md"
  echo "# tasks" > "$spec/10-tasks.md"
  echo "## scenario s" > "$spec/20-acceptance/AC-1.md"
  echo "# verification" > "$spec/25-verification.md"
  printf '%b\n' "$report" > "$spec/30-report.md"
  echo "Verdict: SKIP" > "$spec/40-deploy.md"
  git -C "$repo" init -q
  git -C "$repo" config user.email t@example.com
  git -C "$repo" config user.name T
  git -C "$repo" add -A
  git -C "$repo" commit -qm seed
}

@test "AC-057-06 — colour codes are removed, text kept" {
  local repo="$TMPDIR_HELPER/arc"; mkdir -p "$repo"
  seed_archive_repo "$repo" '\033[0;32mPASS\033[0m'
  run bash -c "cd '$repo' && bash '$REPO_ROOT/scripts/archive-spec.sh' 057-z"
  [ "$status" -eq 0 ]
  ! LC_ALL=C grep -q $'\033' "$repo/docs/changes/057-z.md"
  grep -q 'PASS' "$repo/docs/changes/057-z.md"
}

@test "AC-057-07 — clean input is unchanged" {
  local repo="$TMPDIR_HELPER/arc"; mkdir -p "$repo"
  seed_archive_repo "$repo" 'plain report'
  run bash -c "cd '$repo' && bash '$REPO_ROOT/scripts/archive-spec.sh' 057-z"
  [ "$status" -eq 0 ]
  grep -qx 'plain report' "$repo/docs/changes/057-z.md"
  grep -qx '## Original ask' "$repo/docs/changes/057-z.md"
}

esc_repo() {
  local repo="$TMPDIR_HELPER/esc"; mkdir -p "$repo/docs/changes" "$repo/specs" "$repo/scripts"
  git -C "$repo" init -q
  git -C "$repo" config user.email t@example.com
  git -C "$repo" config user.name T
  echo "$repo"
}

@test "AC-057-08 — tracked file with ESC byte fails" {
  local repo; repo="$(esc_repo)"
  printf 'bad \033[0m\n' > "$repo/docs/changes/x.md"
  git -C "$repo" add -A
  run "$REPO_ROOT/scripts/check-no-escape-bytes.sh" "$repo"
  [ "$status" -eq 1 ]
  [[ "$output" == *"docs/changes/x.md"* ]]
}

@test "AC-057-09 — clean tracked files pass" {
  local repo; repo="$(esc_repo)"
  echo clean > "$repo/docs/changes/x.md"; echo clean > "$repo/specs/y.md"
  git -C "$repo" add -A
  run "$REPO_ROOT/scripts/check-no-escape-bytes.sh" "$repo"
  [ "$status" -eq 0 ]
}

@test "AC-057-10 — untracked and out-of-scope files are ignored" {
  local repo; repo="$(esc_repo)"
  echo clean > "$repo/docs/changes/x.md"
  printf '\033\n' > "$repo/scripts/z.sh"
  git -C "$repo" add docs scripts
  printf '\033\n' > "$repo/specs/y.md"
  run "$REPO_ROOT/scripts/check-no-escape-bytes.sh" "$repo"
  [ "$status" -eq 0 ]
}

@test "AC-057-11 — autopilot path hands stages 2-5d to the driver" {
  grep -q 'scripts/run-spec-build.sh --autopilot' "$REPO_ROOT/commands/spec.md"
  grep -q 'do not run those stages inline' "$REPO_ROOT/commands/spec.md"
}

@test "AC-057-12 — final line names --resume when archive missing" {
  grep -q 'does not exist, the last line you' "$REPO_ROOT/commands/spec.md"
  grep -q 'scripts/run-spec-build.sh --resume <NNN-slug>' "$REPO_ROOT/commands/spec.md"
}

#!/usr/bin/env bats
# ac-047-deploy.bats — acceptance tests for spec 047 Task 4
# (specs/047-retire-extra-pipeline-agents/20-acceptance/AC-047-deploy-evidence.md).
# Hermetic: a stub curl stands in for the health endpoint; no network.

load test_helper
bats_require_minimum_version 1.5.0

SCRIPT="$REPO_ROOT/scripts/verify-production-deploy.sh"

setup() {
  setup_tmpdir
  ROOT="$TMPDIR_HELPER/repo"
  SPEC="$ROOT/specs/904-fe"
  BIN="$TMPDIR_HELPER/bin"
  CANNED="$TMPDIR_HELPER/canned"
  mkdir -p "$SPEC" "$BIN" "$CANNED"
  printf '# fixture spec\n' > "$SPEC/10-tasks.md"
  printf '{}' > "$ROOT/vercel.json"
  cat > "$BIN/curl" <<'STUB'
#!/usr/bin/env bash
code="$(cat "$CANNY/code" 2>/dev/null || echo 000)"
out=""; o_next=0
for a in "$@"; do
  if [ "$o_next" = 1 ]; then out="$a"; o_next=0; else case "$a" in -o) o_next=1;; esac; fi
done
[ -n "$out" ] && printf 'body\n' > "$out"
printf '%s' "$code"
STUB
  chmod +x "$BIN/curl"
  printf '200' > "$CANNED/code"
  export PATH="$BIN:$PATH"
  export CANNY="$CANNED"
  export DEPLOY_URL="http://deploy.invalid"
  export E2E_VERDICT=pass
  unset BUILD_STATUS
}

teardown() { teardown_tmpdir; }

run_deploy() {
  run env CANNY="$CANNED" bash "$SCRIPT" "$@"
}

@test "AC-047-16 — a healthy lane writes a PASS artifact" {
  run_deploy "$SPEC"
  assert_exit_code 0 "$status"
  local f="$SPEC/40-deploy.md"
  [ -f "$f" ]
  grep -q '^Deploy URL: http://deploy.invalid$' "$f"
  grep -q '^Build status: pass$' "$f"
  grep -q '^Health check: pass (HTTP 200)$' "$f"
  grep -q '^E2E: pass$' "$f"
  grep -q '^Verdict: PASS$' "$f"
}

@test "AC-047-17 — a failing check can never produce a PASS" {
  # health 500
  printf '500' > "$CANNED/code"
  run_deploy "$SPEC"
  assert_exit_code 1 "$status"
  local f="$SPEC/40-deploy.md"
  grep -q '^Verdict: FAIL$' "$f"
  ! grep -q '^Verdict: PASS$' "$f"
  grep -q '^Health check: fail (HTTP 500)$' "$f"

  # healthy but E2E fail
  printf '200' > "$CANNED/code"
  run env CANNY="$CANNED" E2E_VERDICT=fail bash "$SCRIPT" "$SPEC"
  assert_exit_code 1 "$status"
  grep -q '^Verdict: FAIL$' "$f"
  ! grep -q '^Verdict: PASS$' "$f"

  # missing deploy URL
  : > "$CANNED/code"
  run env -u DEPLOY_URL CANNY="$CANNED" E2E_VERDICT=pass bash "$SCRIPT" "$SPEC"
  assert_exit_code 1 "$status"
  grep -q '^Verdict: FAIL$' "$f"
  ! grep -q '^Verdict: PASS$' "$f"
}

@test "AC-047-18 — a non-frontend lane records a reasoned skip" {
  rm -f "$ROOT/vercel.json"
  run_deploy "$SPEC"
  assert_exit_code 0 "$status"
  local f="$SPEC/40-deploy.md"
  grep -q '^Verdict: SKIP' "$f"
  grep -qE '^Reason: .+' "$f"
}

@test "AC-047-19 — the script never deploys and no deploy agent remains" {
  ! grep -qE 'vercel deploy|vercel --prod' "$SCRIPT"
  ! grep -rq 'spec-deployer' "$REPO_ROOT/agents" "$REPO_ROOT/commands" "$REPO_ROOT/.agents/skills" 2>/dev/null
  grep -qF 'scripts/verify-production-deploy.sh' "$REPO_ROOT/commands/build.md"
}

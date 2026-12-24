#!/usr/bin/env bash
# run-spec-build.sh — Deterministic build driver for /build and /autopilot
# (ADR 0035, spec 049). Replaces the retired spec-pipeline LLM orchestrator.
#
# Executes stages in deterministic order for each <NNN-slug>:
#   1. judgment-preflight.sh (fail-open unless JUDGMENT_REQUIRED=1 / --require-judgment)
#   2. autopilot-trigger.sh (or --autopilot / SPEC_AUTOPILOT=1)
#   3. Confirm specs/<slug>/10-tasks.md + 20-acceptance/ (normal: halt; autopilot: Stage 1)
#   4. spec-builder + local gates (tests, traceability, principles, secrets, audit-trail, goal-contract)
#      with Phase 1 remediation capped at max 3 rounds
#   5. run-mutation.sh --evidence specs/<slug>/30-report.md
#   6. open-spec-pr.sh --stage 5b <slug>
#   7. Phase 2 post-PR CI check + remediation + repush (independent max 3 rounds)
#   8. Stage 5c / Phase 3 verify-production-deploy.sh (independent max 3 rounds, only after Phase 2 green)
#   9. Stage 5d open-spec-pr.sh --stage 5d <slug>
#
# Usage:
#   scripts/run-spec-build.sh [--autopilot] [--require-judgment] [--tier <mvp|production|multi-service|unknown>] <NNN-slug> [<NNN-slug> ...]
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
AUTOPILOT=0
REQUIRE_JUDGMENT="${JUDGMENT_REQUIRED:-0}"
TIER="${SPEC_TIER:-mvp}"
SLUGS=()
MANIFEST_FILE=""
LAST_STOP_REASON=""
LAST_PR_URL=""

die() {
  echo "ERROR: $*" >&2
  exit 1
}

validate_tier() {
  case "$1" in
    mvp|production|multi-service|unknown) ;;
    *) die "invalid --tier '$1' (expected mvp, production, multi-service, or unknown)" ;;
  esac
}

run_override() {
  local cmd="$1"
  shift
  local suffix="" arg
  for arg in "$@"; do
    suffix+=" $(printf '%q' "$arg")"
  done
  bash -c "${cmd}${suffix}"
}

run_spec_cmd() {
  local override="$1" fallback="$2"
  shift 2
  if [ -n "$override" ]; then
    run_override "$override" "$@"
    return
  fi
  command "$fallback" "$@"
}

parse_args() {
  local raw_args=("$@")
  if [ "$("$SCRIPT_DIR/autopilot-trigger.sh" "${raw_args[@]}")" = "autopilot" ]; then
    AUTOPILOT=1
  fi
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --autopilot) AUTOPILOT=1; shift ;;
      --require-judgment) REQUIRE_JUDGMENT=1; shift ;;
      --tier)
        [ "$#" -ge 2 ] || die "--tier requires an argument (mvp|production|multi-service|unknown)"
        TIER="$2"; shift 2 ;;
      autopilot|AUTOPILOT) AUTOPILOT=1; shift ;;
      -*) die "unknown option '$1'" ;;
      *) SLUGS+=("$1"); shift ;;
    esac
  done
  validate_tier "$TIER"
  [ "${#SLUGS[@]}" -gt 0 ] || die "usage: run-spec-build.sh [--autopilot] [--require-judgment] [--tier <tier>] <NNN-slug> [<NNN-slug> ...]"
}

run_judgment_preflight() {
  if ! run_spec_cmd "${SPEC_JUDGMENT_CMD:-}" "$SCRIPT_DIR/judgment-preflight.sh"; then
    if [ "$REQUIRE_JUDGMENT" = "1" ]; then
      LAST_STOP_REASON="judgment preflight failed (JUDGMENT_REQUIRED=1)"
      return 1
    fi
    echo "WARN: judgment-preflight failed (fail-open)" >&2
  fi
  return 0
}

invoke_specifier() {
  local slug="$1"
  if [ -n "${SPEC_SPECIFIER_CMD:-}" ]; then
    run_override "$SPEC_SPECIFIER_CMD" "$slug"
  else
    opencode run --agent spec-specifier "Formalize specs/$slug/00-informal.md"
  fi
}

invoke_builder() {
  local slug="$1"
  if [ -n "${SPEC_BUILDER_CMD:-}" ]; then
    run_override "$SPEC_BUILDER_CMD" "$slug"
  else
    opencode run --agent spec-builder "Build spec $slug"
  fi
}

ensure_spec_artifacts() {
  local slug="$1"
  if [ -f "specs/$slug/10-tasks.md" ] && [ -d "specs/$slug/20-acceptance" ]; then
    return 0
  fi
  if [ "$AUTOPILOT" -eq 0 ]; then
    echo "ERROR: missing specs/$slug/10-tasks.md or 20-acceptance/ — run /spec first." >&2
    LAST_STOP_REASON="missing spec artifacts (run /spec first)"
    return 1
  fi
  if [ ! -f "specs/$slug/00-informal.md" ]; then
    echo "ERROR: missing specs/$slug/00-informal.md — cannot run Stage 1 in autopilot." >&2
    LAST_STOP_REASON="missing 00-informal.md"
    return 1
  fi
  "$SCRIPT_DIR/autopilot-decisions.sh" add "specs/$slug/45-decisions.md" \
    --condition "Spec artifacts missing in autopilot build" \
    --options "Stop or run Stage 1 (spec-specifier)" \
    --chosen "Run Stage 1 (spec-specifier) from 00-informal.md" \
    --why "Autopilot disposition for missing 10-tasks.md when 00-informal.md exists" \
    --reversibility "Reversible via PR review"
  invoke_specifier "$slug" || { LAST_STOP_REASON="spec-specifier failed"; return 1; }
  [ -f "specs/$slug/10-tasks.md" ] && [ -d "specs/$slug/20-acceptance" ] || {
    LAST_STOP_REASON="spec-specifier did not produce 10-tasks.md and 20-acceptance/"
    return 1
  }
}

bats_executable() {
  local path
  path="$(command -v bats 2>/dev/null)" || return 1
  [ -n "$path" ] && [ -x "$path" ]
}

rule_bats() {
  [ -d scripts/tests ] && bats_executable || return 1
  printf 'bats scripts/tests\n'
}

package_has_script() {
  local name="$1" content rest block key
  [ -f package.json ] || return 1
  content="$(tr -d '[:space:]' < package.json)"
  [[ "$content" == *'"scripts":{'* ]] || return 1
  rest="${content#*\"scripts\":\{}"
  block="${rest%%\}*}"
  key="\"${name}\":"
  [[ "$block" == *"$key"* ]]
}

rule_package_json() {
  package_has_script test || return 1
  if package_has_script 'test:e2e'; then
    printf '%s\n' 'npm test && npm run test:e2e'
    return 0
  fi
  printf 'npm test\n'
}

rule_maven_gradle() {
  if [ -f pom.xml ]; then
    printf 'mvn -q test\n'
    return 0
  fi
  if [ -f build.gradle ] || [ -f build.gradle.kts ]; then
    printf './gradlew test\n'
    return 0
  fi
  return 1
}

rule_go() {
  [ -f go.mod ] || return 1
  printf 'go test ./...\n'
}

rule_python() {
  if [ -f pyproject.toml ] || [ -f pytest.ini ]; then
    printf 'pytest\n'
    return 0
  fi
  return 1
}

rule_cargo() {
  [ -f Cargo.toml ] || return 1
  printf 'cargo test\n'
}

detect_test_cmd() {
  local rule
  for rule in rule_bats rule_package_json rule_maven_gradle rule_go rule_python rule_cargo; do
    if "$rule"; then
      return 0
    fi
  done
  return 1
}

resolve_test_cmd() {
  if [ -n "${SPEC_TEST_CMD:-}" ]; then
    printf '%s\n' "$SPEC_TEST_CMD"
    return 0
  fi
  local resolved
  if ! resolved="$(detect_test_cmd)"; then
    printf '%s\n' 'tests: no test command detected; set SPEC_TEST_CMD' >&2
    return 1
  fi
  printf '%s\n' "$resolved"
}

run_tests_gate() {
  local out_file="$1" resolved
  if ! resolved="$(resolve_test_cmd 2>"$out_file")"; then
    return 1
  fi
  printf 'tests: command: %s\n' "$resolved" >"$out_file"
  run_override "$resolved" >>"$out_file" 2>&1
}

run_one_local_gate() {
  local slug="$1" gate="$2" out_file="$3"
  case "$gate" in
    tests) run_tests_gate "$out_file" ;;
    traceability) run_spec_cmd "${SPEC_TRACEABILITY_CMD:-}" "$SCRIPT_DIR/check-scenario-traceability.sh" --spec "$slug" >"$out_file" 2>&1 ;;
    complexity-and-principles) run_spec_cmd "${SPEC_PRINCIPLES_CMD:-}" "$SCRIPT_DIR/check-code-principles.sh" -BaseRef "${SPEC_BASE_REF:-main}" >"$out_file" 2>&1 ;;
    secrets) run_spec_cmd "${SPEC_SECRETS_CMD:-}" "$SCRIPT_DIR/check-no-hardcoded-secrets.sh" >"$out_file" 2>&1 ;;
    audit-trail) run_spec_cmd "${SPEC_AUDIT_CMD:-}" "$SCRIPT_DIR/check-audit-trail.sh" "$slug" >"$out_file" 2>&1 ;;
    goal-contract) run_spec_cmd "${SPEC_GOAL_CONTRACT_CMD:-}" "$SCRIPT_DIR/check-goal-contract.sh" "$slug" >"$out_file" 2>&1 ;;
    *) return 1 ;;
  esac
}

run_local_gates_subset() {
  local slug="$1"
  shift
  local gates=("$@")
  local failed=() evidence="" tmp_out
  tmp_out="$(mktemp)"
  for g in "${gates[@]}"; do
    if ! run_one_local_gate "$slug" "$g" "$tmp_out"; then
      failed+=("$g")
      evidence="${evidence}[$g] $(cat "$tmp_out")\n"
    fi
  done
  rm -f "$tmp_out"
  FAILED_GATES=("${failed[@]}")
  FAILED_EVIDENCE="$evidence"
  [ "${#FAILED_GATES[@]}" -eq 0 ]
}

run_phase1_loop() {
  local slug="$1"
  invoke_builder "$slug" || { LAST_STOP_REASON="spec-builder failed"; return 1; }

  local gates=(tests traceability complexity-and-principles secrets audit-trail goal-contract)
  if run_local_gates_subset "$slug" "${gates[@]}"; then
    return 0
  fi

  local round=1
  while [ "$round" -le 3 ]; do
    SPEC_FIX_PHASE=1 \
    SPEC_FIX_ROUND="$round" \
    SPEC_FAILING_GATES="${FAILED_GATES[*]}" \
    SPEC_FIX_EVIDENCE="$FAILED_EVIDENCE" \
      invoke_builder "$slug" || { LAST_STOP_REASON="phase 1 builder fix failed (round $round)"; return 1; }
    if run_local_gates_subset "$slug" "${FAILED_GATES[@]}"; then
      return 0
    fi
    round=$((round + 1))
  done

  LAST_STOP_REASON="phase 1 budget exhausted (3/3): ${FAILED_GATES[*]}"
  echo "ERROR: $LAST_STOP_REASON" >&2
  return 1
}

detect_risk() {
  local base_ref="${SPEC_BASE_REF:-main}"
  local out="" parsed=""
  out="$(run_spec_cmd "${SPEC_RISK_CMD:-}" "$SCRIPT_DIR/detect-risk-profile.sh" --diff "$base_ref" 2>/dev/null || true)"
  parsed="$(printf '%s\n' "$out" | sed -n 's/^risk=//p' | head -1)"
  case "$parsed" in
    high|standard) printf '%s' "$parsed" ;;
    *) printf 'standard' ;;
  esac
}

run_mutation_and_stage_5b() {
  local slug="$1"
  local risk
  risk="$(detect_risk)"

  run_spec_cmd "${SPEC_MUTATION_CMD:-}" "$SCRIPT_DIR/run-mutation.sh" --tier "$TIER" --risk "$risk" --evidence "specs/$slug/30-report.md" || {
    LAST_STOP_REASON="mutation gate failed"
    return 1
  }
  if [ "$AUTOPILOT" -eq 1 ]; then
    local dec="specs/$slug/45-decisions.md"
    [ -f "$dec" ] || "$SCRIPT_DIR/autopilot-decisions.sh" none "$dec"
    [ -f "specs/$slug/30-report.md" ] && "$SCRIPT_DIR/autopilot-decisions.sh" mark-report "$dec" "specs/$slug/30-report.md"
  fi
  LAST_PR_URL="$(run_spec_cmd "${SPEC_PR_CMD:-}" "$SCRIPT_DIR/open-spec-pr.sh" --stage 5b "$slug" | tail -1)" || {
    LAST_STOP_REASON="stage 5b open-spec-pr.sh failed"
    return 1
  }
  return 0
}

check_ci_status() {
  local slug="$1" out_file="$2"
  if [ -n "${SPEC_CI_CHECK_CMD:-}" ]; then
    run_override "$SPEC_CI_CHECK_CMD" "$slug" >"$out_file" 2>&1
  else
    gh pr checks --watch >"$out_file" 2>&1
  fi
}

run_phase2_loop() {
  local slug="$1"
  local tmp_out
  tmp_out="$(mktemp)"

  if check_ci_status "$slug" "$tmp_out"; then
    rm -f "$tmp_out"
    return 0
  fi

  local round=1
  while [ "$round" -le 3 ]; do
    local ci_log
    ci_log="$(cat "$tmp_out")"
    SPEC_FIX_PHASE=2 \
    SPEC_FIX_ROUND="$round" \
    SPEC_FAILING_GATES="ci" \
    SPEC_FIX_EVIDENCE="$ci_log" \
      invoke_builder "$slug" || { rm -f "$tmp_out"; LAST_STOP_REASON="phase 2 builder fix failed"; return 1; }
    run_spec_cmd "${SPEC_PR_CMD:-}" "$SCRIPT_DIR/open-spec-pr.sh" --stage repush "$slug" || { rm -f "$tmp_out"; LAST_STOP_REASON="phase 2 repush failed"; return 1; }
    if check_ci_status "$slug" "$tmp_out"; then
      rm -f "$tmp_out"
      return 0
    fi
    round=$((round + 1))
  done

  rm -f "$tmp_out"
  LAST_STOP_REASON="phase 2 CI budget exhausted (3/3)"
  echo "ERROR: $LAST_STOP_REASON" >&2
  return 1
}

run_phase3_loop() {
  local slug="$1"
  local tmp_out
  tmp_out="$(mktemp)"

  if run_spec_cmd "${SPEC_DEPLOY_CMD:-}" "$SCRIPT_DIR/verify-production-deploy.sh" "specs/$slug" >"$tmp_out" 2>&1; then
    rm -f "$tmp_out"
    return 0
  fi

  local round=1
  while [ "$round" -le 3 ]; do
    local deploy_log
    deploy_log="$(cat "$tmp_out")"
    SPEC_FIX_PHASE=3 \
    SPEC_FIX_ROUND="$round" \
    SPEC_FAILING_GATES="deploy" \
    SPEC_FIX_EVIDENCE="$deploy_log" \
      invoke_builder "$slug" || { rm -f "$tmp_out"; LAST_STOP_REASON="phase 3 builder fix failed"; return 1; }
    run_spec_cmd "${SPEC_PR_CMD:-}" "$SCRIPT_DIR/open-spec-pr.sh" --stage repush "$slug" || { rm -f "$tmp_out"; LAST_STOP_REASON="phase 3 repush failed"; return 1; }
    if run_spec_cmd "${SPEC_DEPLOY_CMD:-}" "$SCRIPT_DIR/verify-production-deploy.sh" "specs/$slug" >"$tmp_out" 2>&1; then
      rm -f "$tmp_out"
      return 0
    fi
    round=$((round + 1))
  done

  rm -f "$tmp_out"
  LAST_STOP_REASON="phase 3 deploy budget exhausted (3/3)"
  echo "ERROR: $LAST_STOP_REASON" >&2
  return 1
}

run_stage_5d() {
  local slug="$1"
  run_spec_cmd "${SPEC_PR_CMD:-}" "$SCRIPT_DIR/open-spec-pr.sh" --stage 5d "$slug" || {
    LAST_STOP_REASON="stage 5d archive/push failed"
    return 1
  }
}

run_single_spec() {
  local slug="$1"
  LAST_STOP_REASON=""
  LAST_PR_URL=""

  run_judgment_preflight || return 1
  ensure_spec_artifacts "$slug" || return 1
  run_phase1_loop "$slug" || return 1
  run_mutation_and_stage_5b "$slug" || return 1
  run_phase2_loop "$slug" || return 1
  run_phase3_loop "$slug" || return 1
  run_stage_5d "$slug" || return 1
  return 0
}

record_manifest_entry() {
  local slug="$1" status="$2" detail="$3"
  local dec_path="-"
  [ -f "specs/$slug/45-decisions.md" ] && dec_path="specs/$slug/45-decisions.md"
  printf '%s|%s|%s|%s|-\n' "$slug" "$status" "${detail:-unknown}" "$dec_path" >> "$MANIFEST_FILE"
}

write_autopilot_report() {
  [ "$AUTOPILOT" -eq 1 ] || return 0
  [ -s "$MANIFEST_FILE" ] || return 0
  "$SCRIPT_DIR/autopilot-report.sh" --manifest "$MANIFEST_FILE" --root . >/dev/null
}

main() {
  parse_args "$@"
  MANIFEST_FILE="$(mktemp)"
  trap 'rm -f "$MANIFEST_FILE"' EXIT

  local overall_rc=0 slug
  for slug in "${SLUGS[@]}"; do
    if run_single_spec "$slug"; then
      record_manifest_entry "$slug" "pr" "${LAST_PR_URL:-opened}"
    else
      record_manifest_entry "$slug" "stopped" "${LAST_STOP_REASON:-hard stop}"
      overall_rc=1
      break
    fi
  done

  write_autopilot_report
  exit "$overall_rc"
}

if [ "${BASH_SOURCE[0]}" = "$0" ]; then
  main "$@"
fi

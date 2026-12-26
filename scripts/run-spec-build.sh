#!/usr/bin/env bash
# run-spec-build.sh — Deterministic build driver for /build and /autopilot
# (ADR 0035, spec 049). Replaces the retired spec-pipeline LLM orchestrator.
#
# Executes stages in deterministic order for each <NNN-slug>:
#   1. judgment-preflight.sh (fail-open unless JUDGMENT_REQUIRED=1 / --require-judgment)
#   2. autopilot-trigger.sh (or --autopilot / SPEC_AUTOPILOT=1)
#   3. Confirm specs/<slug>/10-tasks.md + 20-acceptance/ (normal: halt; autopilot: Stage 1)
#   3b. check-opencode-bridge.sh preflight when opencode agents are invoked (ADR 0037)
#   4. principles-budget.sh (handed to spec-builder as SPEC_PRINCIPLES_BUDGET), then
#      spec-builder + local gates (tests, traceability, principles, secrets, audit-trail, goal-contract)
#      with Phase 1 remediation capped at max 3 rounds
#   5. run-mutation.sh --evidence specs/<slug>/30-report.md
#   6. open-spec-pr.sh --stage 5b <slug>
#   7. Phase 2 post-PR CI check + remediation + repush (independent max 3 rounds)
#   8. Stage 5c / Phase 3 verify-production-deploy.sh (independent max 3 rounds, only after Phase 2 green)
#   9. Stage 5d open-spec-pr.sh --stage 5d <slug>
#
# Usage:
#   scripts/run-spec-build.sh [--autopilot] [--require-judgment] [--tier <mvp|production|multi-service|unknown>] <NNN-slug> [<NNN-slug> ...]
#   scripts/run-spec-build.sh --resume <NNN-slug>   # finish missing stages 5c/5d only (spec 056)
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
AUTOPILOT=0
REQUIRE_JUDGMENT="${JUDGMENT_REQUIRED:-0}"
TIER="${SPEC_TIER:-mvp}"
SLUGS=()
MANIFEST_FILE=""
LAST_STOP_REASON=""
LAST_PR_URL=""
RESUME=0
PR_OPENED=0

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

parse_args() {
  local raw_args=("$@")
  if [ "$("$SCRIPT_DIR/autopilot-trigger.sh" "${raw_args[@]}")" = "autopilot" ]; then
    AUTOPILOT=1
  fi
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --autopilot) AUTOPILOT=1; shift ;;
      --require-judgment) REQUIRE_JUDGMENT=1; shift ;;
      --resume) RESUME=1; shift ;;
      --tier)
        [ "$#" -ge 2 ] || die "--tier requires an argument (mvp|production|multi-service|unknown)"
        TIER="$2"; shift 2 ;;
      autopilot|AUTOPILOT) AUTOPILOT=1; shift ;;
      -*) die "unknown option '$1'" ;;
      *) SLUGS+=("$1"); shift ;;
    esac
  done
  validate_tier "$TIER"
  [ "${#SLUGS[@]}" -gt 0 ] || die "usage: run-spec-build.sh [--autopilot] [--require-judgment] [--tier <tier>] <NNN-slug> [<NNN-slug> ...] | --resume <NNN-slug>"
}

# The single override evaluator: SPEC_*_CMD values are shell command lines
# (&&, pipes, quoted args). Driver arguments are forwarded as separate words.
# With no override the default executable runs directly.
run_override() {
  local override="$1" default="$2"
  shift 2
  if [ -n "$override" ]; then
    bash -c "$override \"\$@\"" _ "$@"
  else
    "$default" "$@"
  fi
}

pr_cmd() { run_override "${SPEC_PR_CMD:-}" "$SCRIPT_DIR/open-spec-pr.sh" "$@"; }
deploy_cmd() { run_override "${SPEC_DEPLOY_CMD:-}" "$SCRIPT_DIR/verify-production-deploy.sh" "$@"; }

run_judgment_preflight() {
  if ! run_override "${SPEC_JUDGMENT_CMD:-}" "$SCRIPT_DIR/judgment-preflight.sh"; then
    if [ "$REQUIRE_JUDGMENT" = "1" ]; then
      LAST_STOP_REASON="judgment preflight failed (JUDGMENT_REQUIRED=1)"
      return 1
    fi
    echo "WARN: judgment-preflight failed (fail-open)" >&2
  fi
  return 0
}

# Run a pipeline agent headlessly. Plain `opencode run` attaches to the shared
# background service (`opencode serve --service`), which resolves
# opencode.json `{env:SPEC_*_MODEL}` from the SERVICE's environment, not this
# shell's — a service started from another repo silently runs the wrong model.
# `--standalone` resolves from the caller's env. SPEC_OPENCODE_SERVER=<url>
# opts into a specific server via `--server` instead.
run_opencode_agent() {
  local agent="$1" model_var="$2" prompt="$3"
  local model="${!model_var:-}"
  if [ -z "$model" ]; then
    LAST_STOP_REASON="$model_var is unset"
    echo "ERROR: $model_var is unset — $agent would resolve to an empty model. Load config/model.local.env (direnv allow) first." >&2
    return 1
  fi
  local mode=(--standalone)
  if [ -n "${SPEC_OPENCODE_SERVER:-}" ]; then
    mode=(--server "$SPEC_OPENCODE_SERVER")
  fi
  echo "INFO: $agent model: $model_var=$model (opencode ${mode[*]})" >&2
  opencode "${mode[@]}" run --agent "$agent" "$prompt"
}

invoke_specifier() {
  local slug="$1"
  if [ -n "${SPEC_SPECIFIER_CMD:-}" ]; then
    run_override "$SPEC_SPECIFIER_CMD" "" "$slug"
  else
    run_opencode_agent spec-specifier SPEC_SPECIFIER_MODEL "Formalize specs/$slug/00-informal.md"
  fi
}

invoke_builder() {
  local slug="$1"
  if [ -n "${SPEC_BUILDER_CMD:-}" ]; then
    run_override "$SPEC_BUILDER_CMD" "" "$slug"
  else
    run_opencode_agent spec-builder SPEC_BUILDER_MODEL "Build spec $slug"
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
  local specifier_rc=0
  invoke_specifier "$slug" || specifier_rc=$?
  if [ ! -f "specs/$slug/10-tasks.md" ]; then
    echo "ERROR: stage 1 (spec-specifier) ended without specs/$slug/10-tasks.md" >&2
    LAST_STOP_REASON="spec-specifier ended without 10-tasks.md"
    return 1
  fi
  [ "$specifier_rc" -eq 0 ] || { LAST_STOP_REASON="spec-specifier failed"; return 1; }
  [ -d "specs/$slug/20-acceptance" ] || {
    echo "ERROR: stage 1 (spec-specifier) ended without specs/$slug/20-acceptance/" >&2
    LAST_STOP_REASON="spec-specifier did not produce 20-acceptance/"
    return 1
  }
}

# Gate defaults (ADR 0037): base ref = merge-base with origin's default branch
# (SPEC_BASE_REF overrides); test command detected from the child repo stack
# (SPEC_TEST_CMD overrides); principles gate change-scoped via -BaseRef
# (SPEC_PRINCIPLES_CMD overrides).
resolve_base_ref() {
  if [ -n "${SPEC_BASE_REF:-}" ]; then printf '%s' "$SPEC_BASE_REF"; return 0; fi
  "$SCRIPT_DIR/spec-gate-defaults.sh" base-ref 2>/dev/null
}

default_test_cmd() {
  "$SCRIPT_DIR/spec-gate-defaults.sh" test-cmd || echo "false # no test stack detected; set SPEC_TEST_CMD"
}

run_principles_gate() {
  local base
  if [ -n "${SPEC_PRINCIPLES_CMD:-}" ]; then run_override "$SPEC_PRINCIPLES_CMD" ""; return; fi
  if base="$(resolve_base_ref)" && [ -n "$base" ]; then
    "$SCRIPT_DIR/check-code-principles.sh" -BaseRef "$base"
  else
    "$SCRIPT_DIR/check-code-principles.sh"
  fi
}

principles_budget() {
  local base
  base="$(resolve_base_ref || true)"
  run_override "${SPEC_BUDGET_CMD:-}" "$SCRIPT_DIR/principles-budget.sh" ${base:+"$base"} 2>&1 || true
}

run_bridge_preflight() {
  if [ -z "${SPEC_BRIDGE_CMD:-}" ] && [ -n "${SPEC_BUILDER_CMD:-}" ] && [ -n "${SPEC_SPECIFIER_CMD:-}" ]; then
    return 0
  fi
  if ! run_override "${SPEC_BRIDGE_CMD:-}" "$SCRIPT_DIR/check-opencode-bridge.sh"; then
    LAST_STOP_REASON="opencode.json bridge preflight failed (copy templates/opencode.json.bridge)"
    echo "ERROR: $LAST_STOP_REASON" >&2
    return 1
  fi
}

run_one_local_gate() {
  local slug="$1" gate="$2" out_file="$3"
  local test_cmd="${SPEC_TEST_CMD:-$(default_test_cmd)}"

  case "$gate" in
    tests)                     { echo "tests gate: $test_cmd"; run_override "$test_cmd" ""; } >"$out_file" 2>&1 ;;
    traceability)              run_override "${SPEC_TRACEABILITY_CMD:-}" "$SCRIPT_DIR/check-scenario-traceability.sh" --spec "$slug" >"$out_file" 2>&1 ;;
    complexity-and-principles) run_principles_gate >"$out_file" 2>&1 ;;
    ux-laws)                   run_override "${SPEC_UX_LAWS_CMD:-}" "$SCRIPT_DIR/check-ux-laws.sh" >"$out_file" 2>&1 ;;
    secrets)                   run_override "${SPEC_SECRETS_CMD:-}" "$SCRIPT_DIR/check-no-hardcoded-secrets.sh" >"$out_file" 2>&1 ;;
    audit-trail)               run_override "${SPEC_AUDIT_CMD:-}" "$SCRIPT_DIR/check-audit-trail.sh" "$slug" >"$out_file" 2>&1 ;;
    goal-contract)             run_override "${SPEC_GOAL_CONTRACT_CMD:-}" "$SCRIPT_DIR/check-goal-contract.sh" "$slug" >"$out_file" 2>&1 ;;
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
      [ "$g" != complexity-and-principles ] || evidence="${evidence}[principles-budget] $(principles_budget)\n"
    fi
  done
  rm -f "$tmp_out"
  FAILED_GATES=("${failed[@]}")
  FAILED_EVIDENCE="$evidence"
  [ "${#FAILED_GATES[@]}" -eq 0 ]
}

run_phase1_loop() {
  local slug="$1"
  SPEC_PRINCIPLES_BUDGET="$(principles_budget)"
  export SPEC_PRINCIPLES_BUDGET
  invoke_builder "$slug" || { LAST_STOP_REASON="spec-builder failed"; return 1; }

  local gates=(tests traceability complexity-and-principles ux-laws secrets audit-trail goal-contract)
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

risk_base_ref() {
  if [ -n "${SPEC_BASE_REF:-}" ]; then printf '%s' "$SPEC_BASE_REF"; return 0; fi
  if git rev-parse --verify --quiet origin/main >/dev/null 2>&1; then
    printf '%s' "origin/main"
    return 0
  fi
  printf '%s' "main"
}

detect_risk() {
  local base_ref
  base_ref="$(risk_base_ref)"
  local out="" parsed=""
  echo "INFO: risk profile base ref: $base_ref" >&2
  if [ -n "${SPEC_RISK_CMD:-}" ] || [ -x "$SCRIPT_DIR/detect-risk-profile.sh" ]; then
    out="$(run_override "${SPEC_RISK_CMD:-}" "$SCRIPT_DIR/detect-risk-profile.sh" --diff "$base_ref" 2>/dev/null || true)"
    parsed="$(printf '%s\n' "$out" | sed -n 's/^risk=//p' | head -1)"
  fi
  case "$parsed" in
    high|standard) printf '%s' "$parsed" ;;
    *) printf 'standard' ;;
  esac
}

run_mutation_and_stage_5b() {
  local slug="$1"
  local risk
  risk="$(detect_risk)"

  run_override "${SPEC_MUTATION_CMD:-}" "$SCRIPT_DIR/run-mutation.sh" --tier "$TIER" --risk "$risk" --evidence "specs/$slug/30-report.md" || {
    LAST_STOP_REASON="mutation gate failed"
    return 1
  }
  if [ "$AUTOPILOT" -eq 1 ]; then
    local dec="specs/$slug/45-decisions.md"
    [ -f "$dec" ] || "$SCRIPT_DIR/autopilot-decisions.sh" none "$dec"
    [ -f "specs/$slug/30-report.md" ] && "$SCRIPT_DIR/autopilot-decisions.sh" mark-report "$dec" "specs/$slug/30-report.md"
  fi
  LAST_PR_URL="$(pr_cmd --stage 5b "$slug" | tail -1)" || {
    LAST_STOP_REASON="stage 5b open-spec-pr.sh failed"
    return 1
  }
  PR_OPENED=1
  return 0
}

check_ci_status() {
  local slug="$1" out_file="$2"
  if [ -n "${SPEC_CI_CHECK_CMD:-}" ]; then
    run_override "$SPEC_CI_CHECK_CMD" "" "$slug" >"$out_file" 2>&1
  else
    gh pr checks --watch >"$out_file" 2>&1
  fi
}

workspace_fingerprint() {
  local head dirty
  head="$(git rev-parse HEAD 2>/dev/null || printf 'no-git')"
  dirty="$(git status --porcelain 2>/dev/null || true)"
  printf '%s|%s' "$head" "$dirty"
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
    local ci_log before after
    ci_log="$(cat "$tmp_out")"
    before="$(workspace_fingerprint)"
    SPEC_FIX_PHASE=2 \
    SPEC_FIX_ROUND="$round" \
    SPEC_FAILING_GATES="ci" \
    SPEC_FIX_EVIDENCE="$ci_log" \
      invoke_builder "$slug" || { rm -f "$tmp_out"; LAST_STOP_REASON="phase 2 builder fix failed"; return 1; }
    after="$(workspace_fingerprint)"
    if [ "$before" = "$after" ]; then
      rm -f "$tmp_out"
      LAST_STOP_REASON="phase 2 CI still red and the builder made no changes — not retrying"
      echo "ERROR: $LAST_STOP_REASON" >&2
      return 1
    fi
    pr_cmd --stage repush "$slug" || { rm -f "$tmp_out"; LAST_STOP_REASON="phase 2 repush failed"; return 1; }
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

  if deploy_cmd "specs/$slug" >"$tmp_out" 2>&1; then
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
    pr_cmd --stage repush "$slug" || { rm -f "$tmp_out"; LAST_STOP_REASON="phase 3 repush failed"; return 1; }
    if deploy_cmd "specs/$slug" >"$tmp_out" 2>&1; then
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
  pr_cmd --stage 5d "$slug" || {
    LAST_STOP_REASON="stage 5d archive/push failed"
    return 1
  }
}

# Green 30-report.md: same rule open-spec-pr.sh enforces (spec 056 decision 2).
resume_report_green() {
  local report="specs/$1/30-report.md" block
  [ -s "$report" ] || { LAST_STOP_REASON="30-report.md missing or empty"; return 1; }
  if grep -qE '(:[[:space:]]*(FAIL|BLOCK)\b|\|[[:space:]]*(FAIL|BLOCK)[[:space:]]*\||^(FAIL|BLOCK)\b)' "$report"; then
    LAST_STOP_REASON="30-report.md contains a FAIL or BLOCK verdict"; return 1
  fi
  grep -q '^## Mutation testing' "$report" || { LAST_STOP_REASON="30-report.md lacks ## Mutation testing block"; return 1; }
  block="$(awk '/^## Mutation testing/{f=1;next} f && /^## /{exit} f{print}' "$report")"
  if printf '%s\n' "$block" | grep -qE '(^|[^A-Za-z])(FAIL|BLOCK)([^A-Za-z]|$)'; then
    LAST_STOP_REASON="Mutation testing block contains FAIL/BLOCK"; return 1
  fi
}

resume_spec() {
  local slug="$1"
  local deploy_cmd="${SPEC_DEPLOY_CMD:-$SCRIPT_DIR/verify-production-deploy.sh}"
  LAST_STOP_REASON=""
  LAST_PR_URL=""
  PR_OPENED=1
  resume_report_green "$slug" || return 1
  if grep -qE '^[[:space:]]*([-*][[:space:]]+)?(\*\*)?Verdict:[[:space:]]*ESCALATED' "specs/$slug/40-deploy.md" 2>/dev/null; then
    LAST_STOP_REASON="40-deploy.md records Verdict: ESCALATED; deploy is the human's to resolve"
    return 1
  fi
  if [ ! -f "specs/$slug/40-deploy.md" ]; then
    "$deploy_cmd" "specs/$slug" || { LAST_STOP_REASON="resume: deploy verification failed"; return 1; }
  elif [ -f "docs/changes/$slug.md" ]; then
    echo "Spec $slug already complete (40-deploy.md and docs/changes/$slug.md exist)."
    return 0
  fi
  run_stage_5d "$slug"
}

run_single_spec() {
  local slug="$1"
  LAST_STOP_REASON=""
  LAST_PR_URL=""

  run_judgment_preflight || return 1
  run_bridge_preflight || return 1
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
    if { [ "$RESUME" -eq 1 ] && resume_spec "$slug"; } || { [ "$RESUME" -eq 0 ] && run_single_spec "$slug"; }; then
      record_manifest_entry "$slug" "pr" "${LAST_PR_URL:-opened}"
    else
      record_manifest_entry "$slug" "stopped" "${LAST_STOP_REASON:-hard stop}"
      overall_rc=1
      break
    fi
  done

  write_autopilot_report
  if [ "$overall_rc" -ne 0 ] && [ "$PR_OPENED" -eq 1 ]; then
    echo "ERROR: ${LAST_STOP_REASON:-stopped}" >&2
    echo "Resume with: scripts/run-spec-build.sh --resume $slug" >&2
  fi
  exit "$overall_rc"
}

main "$@"

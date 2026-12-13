#!/usr/bin/env bats
# ac-039-lite-wiring.bats — spec 039's wiring suite, rewritten for spec 046.
# The profile decision moved to scripts/resolve-pipeline-mode.sh; this suite
# asserts the documents and orchestration layer point at that single owner and
# that no old trigger/classifier remains.

load test_helper
bats_require_minimum_version 1.5.0

DOC="$REPO_ROOT/docs/SPEC_PIPELINE.md"
LITE_DOC="$REPO_ROOT/docs/spec-pipeline/lite-mode.md"
HARNESS_DOC="$REPO_ROOT/docs/spec-pipeline/harness-modes.md"
ADR_README="$REPO_ROOT/docs/adr/README.md"
ORCH_CHECK="$REPO_ROOT/scripts/check-orchestration.sh"
SKILLS_CHECK="$REPO_ROOT/scripts/check-skills.sh"
RESOLVE="$REPO_ROOT/scripts/resolve-pipeline-mode.sh"

setup() { setup_tmpdir; }
teardown() { teardown_tmpdir; }

flatten() { cat "$@" | tr '\n' ' ' | tr -s ' '; }

# new_spec <slug> — a minimal spec folder the resolver accepts.
new_spec() {
  local d="$TMPDIR_HELPER/repo/specs/$1"
  mkdir -p "$d/20-acceptance"
  printf '# fixture tasks\n\nSee `docs/FOO.md`.\n' > "$d/10-tasks.md"
  : > "$d/20-acceptance/acceptance.md"
  printf '%s\n' "$d"
}

# ── single owner and removed classifiers ──────────────────────────────────

@test "unit: the resolver exists and the old trigger/classifier are gone" {
  [ -f "$RESOLVE" ]
  [ ! -e "$REPO_ROOT/scripts/lite-trigger.sh" ]
  [ ! -e "$REPO_ROOT/scripts/classify-spec-size.sh" ]
}

@test "unit: §Lite mode names the resolver and the harness-modes owner" {
  local body
  body="$(md_section "$DOC" '## Lite mode')"
  [[ "$body" == *'scripts/resolve-pipeline-mode.sh'* ]]
  [[ "$body" == *'docs/spec-pipeline/harness-modes.md'* ]]
  [[ "$body" != *'lite-trigger.sh'* ]]
  [[ "$body" != *'classify-spec-size.sh'* ]]
}

@test "unit: harness-modes.md owns the rules, aliases, and exit codes" {
  local flat
  flat="$(flatten "$HARNESS_DOC")"
  [[ "$flat" == *'frontier (3) > standard (2) > small (1) > unknown (0)'* ]]
  [[ "$flat" == *'unknown-class'* ]]
  [[ "$flat" == *'fast-class'* ]]
  [[ "$flat" == *'frontier-class'* ]]
  [[ "$flat" == *'split-refused-weak-verifier'* ]]
  [[ "$flat" == *'rank(verifier) >= rank(implementer)'* ]]
  [[ "$flat" == *'production'* ]]
  [[ "$flat" == *'multi-service'* ]]
  [[ "$flat" == *'human_review=required'* ]]
  [[ "$flat" == *'required_gates='* ]]
  [[ "$flat" == *'`lite` and `full`'* ]]
  [[ "$flat" == *'`implements=2`'* ]]
  [[ "$flat" == *'exit codes'* ]] || [[ "$flat" == *'Exit codes'* ]]
}

@test "unit: lite-mode.md records both legacy tokens as two-agent aliases" {
  local flat
  flat="$(flatten "$LITE_DOC")"
  [[ "$flat" == *'compatibility alias'* ]]
  [[ "$flat" == *'`lite`'* ]]
  [[ "$flat" == *'`full`'* ]]
  [[ "$flat" == *'`implements=2`'* ]]
  [[ "$flat" == *'tier-based'* ]]
  [[ "$flat" == *'scripts/resolve-pipeline-mode.sh'* ]]
  [[ "$flat" != *'lite-trigger.sh'* ]]
  [[ "$flat" != *'classify-spec-size.sh'* ]]
}

@test "unit: no agent, command, or harness skill carries a class mapping" {
  run grep -rl 'frontier' "$REPO_ROOT/agents" "$REPO_ROOT/commands" "$REPO_ROOT/.agents/skills" 2>/dev/null
  [ "$status" -ne 0 ]
  [ -z "$output" ]
}

@test "unit: every resolver fixture stays within the two-agent ceiling" {
  local d impl ver profile implements
  for impl in frontier standard small unknown; do
    d="$(new_spec "ceiling-$impl")"
    run --separate-stderr env SPEC_IMPLEMENTER_CLASS="$impl" SPEC_VERIFIER_CLASS="$impl" \
      bash "$RESOLVE" "$d"
    [ "$status" -eq 0 ]
    profile="$(printf '%s\n' "$output" | sed -n 's/^profile=//p')"
    implements="$(printf '%s\n' "$output" | sed -n 's/^implements=//p')"
    case "$profile" in
      single) [ "$implements" -eq 1 ] ;;
      split) [ "$implements" -eq 2 ] ;;
      *) echo "unexpected profile: $profile" >&2; return 1 ;;
    esac
    [ "$implements" -le 2 ]
  done
}

# ── ADR and repo gates ────────────────────────────────────────────────────

@test "unit: the ADR is indexed once with status Proposed" {
  [ -f "$REPO_ROOT/docs/adr/0032-one-agent-per-task.md" ]
  [ "$(grep -c '0032-one-agent-per-task.md' "$ADR_README")" -eq 1 ]
  grep -E '^\| 0031 \|' "$ADR_README" | grep -q 'Proposed'
}

@test "unit: check-orchestration and check-skills still exit 0" {
  run bash "$ORCH_CHECK"
  [ "$status" -eq 0 ]
  [[ "$output" == *"All orchestration references valid."* ]]
  run bash "$SKILLS_CHECK"
  [ "$status" -eq 0 ]
}

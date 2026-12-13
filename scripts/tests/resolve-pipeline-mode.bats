#!/usr/bin/env bats
# resolve-pipeline-mode.bats — acceptance tests for spec 046 Tasks 3-4
# (specs/046-one-agent-per-task/20-acceptance/AC-046-resolver.md and
# AC-046-split-guard.md). The resolver is the single owner of the profile
# decision; the output domain is closed at one or two implementing agents.

load test_helper
bats_require_minimum_version 1.5.0

RESOLVE="$REPO_ROOT/scripts/resolve-pipeline-mode.sh"
HARNESS_DOC="$REPO_ROOT/docs/spec-pipeline/harness-modes.md"

setup() { setup_tmpdir; }
teardown() { teardown_tmpdir; }

# new_spec <slug> [tier] — a fixture spec folder with a readable 10-tasks.md.
new_spec() {
  local slug="$1" tier="${2:-}"
  local d="$TMPDIR_HELPER/repo/specs/$slug"
  mkdir -p "$d/20-acceptance"
  printf '# fixture tasks\n\nSee `docs/FOO.md`.\n' > "$d/10-tasks.md"
  : > "$d/20-acceptance/acceptance.md"
  [ -z "$tier" ] || printf '# fixture\n\n## Conformance tier: %s\n' "$tier" > "$d/AGENTS.md"
  printf '%s\n' "$d"
}

resolve() { # resolve <implementer> <verifier> <spec-dir> [args...]
  local impl="$1" ver="$2" dir="$3"
  shift 3
  run --separate-stderr env SPEC_IMPLEMENTER_CLASS="$impl" SPEC_VERIFIER_CLASS="$ver" \
    bash "$RESOLVE" "$dir" "$@"
}

resolve_unset() { # resolve_unset <spec-dir> [args...]
  local dir="$1"
  shift
  run --separate-stderr env -u SPEC_IMPLEMENTER_CLASS -u SPEC_VERIFIER_CLASS \
    bash "$RESOLVE" "$dir" "$@"
}

resolve_ver_unset() { # resolve_ver_unset <implementer> <spec-dir> [args...]
  local impl="$1" dir="$2"
  shift 2
  run --separate-stderr env -u SPEC_VERIFIER_CLASS SPEC_IMPLEMENTER_CLASS="$impl" \
    bash "$RESOLVE" "$dir" "$@"
}

assert_has() {
  [[ "$output" == *"$1"* ]] || { echo "stdout missing: $1" >&2; return 1; }
}

assert_stderr_has() {
  [[ "$stderr" == *"$1"* ]] || { echo "stderr missing: $1" >&2; return 1; }
}

# ── AC-046-10 — the output contract fixes the agent count ───────────────────

@test "AC-046-10: frontier/frontier prints the six keys and single" {
  local d
  d="$(new_spec frontier-single)"
  resolve frontier frontier "$d"
  [ "$status" -eq 0 ]
  assert_has 'profile=single'
  assert_has 'implements=1'
  assert_has 'risk=standard'
  assert_has 'human_review=optional'
  assert_has 'strength=verified'
  assert_has 'reason=frontier-class'
}

@test "AC-046-10: every fixture maps single to 1 and split to 2, never above 2" {
  local pair impl ver profile implements d
  for pair in frontier:frontier standard:standard small:small standard:small unknown:unknown; do
    impl="${pair%%:*}"
    ver="${pair##*:}"
    d="$(new_spec "table-$impl-$ver")"
    resolve "$impl" "$ver" "$d"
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

# ── AC-046-11 — unknown or undeclared class resolves to split ──────────────

@test "AC-046-11: unset classes split unverified and never assume frontier" {
  local d
  d="$(new_spec unset-class)"
  resolve_unset "$d"
  [ "$status" -eq 0 ]
  assert_has 'profile=split'
  assert_has 'implements=2'
  assert_has 'strength=unverified'
  assert_has 'reason=unknown-class'
}

@test "AC-046-11: explicit unknown/unknown splits unverified" {
  local d
  d="$(new_spec unknown-class)"
  resolve unknown unknown "$d"
  [ "$status" -eq 0 ]
  assert_has 'profile=split'
  assert_has 'implements=2'
  assert_has 'strength=unverified'
  assert_has 'reason=unknown-class'
}

# ── AC-046-12 — fast classes split; frontier is solo across all tiers ──────

@test "AC-046-12: standard/standard splits verified via fast-class" {
  local d
  d="$(new_spec standard-class)"
  resolve standard standard "$d"
  [ "$status" -eq 0 ]
  assert_has 'profile=split'
  assert_has 'implements=2'
  assert_has 'strength=verified'
  assert_has 'reason=fast-class'
}

@test "AC-046-12: small/small splits verified" {
  local d
  d="$(new_spec small-class)"
  resolve small small "$d"
  [ "$status" -eq 0 ]
  assert_has 'profile=split'
  assert_has 'implements=2'
  assert_has 'strength=verified'
}

@test "AC-046-12: frontier stays single on mvp, production, and multi-service" {
  local tier d
  for tier in mvp production multi-service; do
    d="$(new_spec "frontier-$tier" "$tier")"
    resolve frontier frontier "$d"
    [ "$status" -eq 0 ]
    assert_has 'profile=single'
    assert_has 'implements=1'
    assert_has 'reason=frontier-class'
  done
}

# ── AC-046-13 — an explicit flag wins and is recorded as an override ───────

@test "AC-046-13: --profile single on standard is an explicit override" {
  local d
  d="$(new_spec override-single)"
  resolve standard standard "$d" --profile single
  [ "$status" -eq 0 ]
  assert_has 'profile=single'
  assert_has 'implements=1'
  assert_has 'reason=override'
  assert_has 'human_review=required'
  grep -qx 'Chosen: single' "$d/45-decisions.md"
  grep -qE '^Why: .*implementer=standard' "$d/45-decisions.md"
  grep -qE '^Why: .*rule=override' "$d/45-decisions.md"
  grep -qE '^Why: .*override=explicit' "$d/45-decisions.md"
}

# ── AC-046-14 — the decision is logged in the six-line format ─────────────

@test "AC-046-14: one six-line entry names the class and the rule" {
  local d label
  d="$(new_spec decision-log)"
  resolve standard standard "$d"
  [ "$status" -eq 0 ]
  [ "$(grep -c '^Condition:' "$d/45-decisions.md")" -eq 1 ]
  for label in Condition Options Chosen Why Reversibility At; do
    grep -qE "^${label}:" "$d/45-decisions.md"
  done
  grep -qx 'Chosen: split' "$d/45-decisions.md"
  grep -qE '^Why: .*implementer=standard verifier=standard.*rule=fast-class' "$d/45-decisions.md"
  grep -qE '^At: [0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$' "$d/45-decisions.md"
}

# ── AC-046-15 — a third profile token is refused, never resolved ──────────

@test "AC-046-15: invalid profile tokens exit 2 and write no decision" {
  local token d
  for token in triple full-chain three; do
    d="$(new_spec "invalid-$token")"
    resolve_unset "$d" --profile "$token"
    [ "$status" -eq 2 ]
    [[ "$output" != *"profile="* ]]
    [ ! -f "$d/45-decisions.md" ]
    assert_stderr_has "$token"
  done
}

@test "AC-046-15: --agents 3 is refused and named on stderr" {
  local d
  d="$(new_spec invalid-agents)"
  resolve_unset "$d" --agents 3
  [ "$status" -eq 2 ]
  [[ "$output" != *"profile="* ]]
  [ ! -f "$d/45-decisions.md" ]
  assert_stderr_has '3'
}

# ── AC-046-16 — legacy tokens remain aliases inside the ceiling ───────────

@test "AC-046-16: lite and full both map to split with two agents" {
  local d
  d="$(new_spec alias-lite)"
  resolve standard standard "$d" lite
  [ "$status" -eq 0 ]
  assert_has 'profile=split'
  assert_has 'implements=2'
  d="$(new_spec alias-full)"
  resolve standard standard "$d" full
  [ "$status" -eq 0 ]
  assert_has 'profile=split'
  assert_has 'implements=2'
  grep -qF 'lite' "$HARNESS_DOC"
  grep -qF 'full' "$HARNESS_DOC"
}

@test "AC-046-16: the old trigger and classifier are gone" {
  [ ! -e "$REPO_ROOT/scripts/lite-trigger.sh" ]
  [ ! -e "$REPO_ROOT/scripts/classify-spec-size.sh" ]
}

# ── AC-046-09 — the resolver reads capability from the environment ─────────

@test "AC-046-09: the resolver reads both capability variables and never prompts" {
  grep -qF 'SPEC_IMPLEMENTER_CLASS' "$RESOLVE"
  grep -qF 'SPEC_VERIFIER_CLASS' "$RESOLVE"
  local d
  d="$(new_spec env-read)"
  resolve frontier frontier "$d"
  [ "$status" -eq 0 ]
  assert_has 'profile=single'
}

# ── AC-046-17 — a weaker verifier refuses split ───────────────────────────

@test "AC-046-17: standard/small falls back to single and records the refusal" {
  local d
  d="$(new_spec weak-standard-small)"
  resolve standard small "$d"
  [ "$status" -eq 0 ]
  assert_has 'profile=single'
  assert_has 'implements=1'
  assert_has 'reason=split-refused-weak-verifier'
  [[ "$output" != *'profile=split'* ]]
  assert_stderr_has 'standard'
  assert_stderr_has 'small'
  grep -qx 'Chosen: single' "$d/45-decisions.md"
  grep -qE '^Why: .*split-refused-weak-verifier' "$d/45-decisions.md"
}

# ── AC-046-18 — equal ranks split; unknown pairs are unverified ───────────

@test "AC-046-18: small/small splits verified with no refusal" {
  local d
  d="$(new_spec equal-small)"
  resolve small small "$d"
  [ "$status" -eq 0 ]
  assert_has 'profile=split'
  assert_has 'implements=2'
  assert_has 'strength=verified'
  [[ "$stderr" != *'refused'* ]]
}

@test "AC-046-18: unknown/unknown splits unverified and prints no refusal" {
  local d
  d="$(new_spec equal-unknown)"
  resolve unknown unknown "$d"
  [ "$status" -eq 0 ]
  assert_has 'profile=split'
  assert_has 'implements=2'
  assert_has 'strength=unverified'
  [[ "$stderr" != *'refused'* ]]
}

@test "AC-046-18: a stronger verifier permits split" {
  local d
  d="$(new_spec stronger-verifier)"
  resolve small standard "$d"
  [ "$status" -eq 0 ]
  assert_has 'profile=split'
  assert_has 'implements=2'
  assert_has 'strength=verified'
  [[ "$stderr" != *'refused'* ]]
}

@test "AC-046-18: an unknown implementer with a known verifier splits unverified" {
  local d
  d="$(new_spec unknown-impl-known-ver)"
  resolve unknown standard "$d"
  [ "$status" -eq 0 ]
  assert_has 'profile=split'
  assert_has 'implements=2'
  assert_has 'strength=unverified'
  assert_has 'reason=unknown-class'
}

# ── AC-046-19 — an explicit split cannot override the strength rule ───────

@test "AC-046-19: --profile split with a weaker verifier still resolves single" {
  local d
  d="$(new_spec explicit-split-weak)"
  resolve frontier small "$d" --profile split
  [ "$status" -eq 0 ]
  assert_has 'profile=single'
  assert_has 'implements=1'
  [[ "$output" != *'profile=split'* ]]
}

# ── AC-046-20 — an unset verifier cannot check a known implementer ────────

@test "AC-046-20: standard with an unset verifier falls back to single" {
  local d
  d="$(new_spec unset-verifier)"
  resolve_ver_unset standard "$d"
  [ "$status" -eq 0 ]
  assert_has 'profile=single'
  assert_has 'reason=split-refused-weak-verifier'
}

@test "AC-046-20: frontier/frontier with --profile split keeps split" {
  local d
  d="$(new_spec explicit-split-equal)"
  resolve frontier frontier "$d" --profile split
  [ "$status" -eq 0 ]
  assert_has 'profile=split'
  assert_has 'implements=2'
}

#!/usr/bin/env bats
# ac-046-adr.bats — acceptance tests for spec 046 Task 1
# (specs/046-one-agent-per-task/20-acceptance/AC-046-adr.md).

load test_helper
bats_require_minimum_version 1.5.0

ADR="$REPO_ROOT/docs/adr/0032-one-agent-per-task.md"
README="$REPO_ROOT/docs/adr/README.md"
GOV="$REPO_ROOT/scripts/check-governance.sh"

setup() { setup_tmpdir; }
teardown() { teardown_tmpdir; }

# section_body <file> <heading> — the body up to the next heading of the same or
# higher level (a level-2 heading stops at the next `##` or `###`).
section_body() {
  awk -v want="$2" '
    $0 == want { found = 1; next }
    found && /^##/ { exit }
    found { print }
  ' "$1"
}

# ── AC-046-01 — the ADR follows the mandated template ──────────────────────

@test "AC-046-01: the ADR carries the mandated headings in order with Status Proposed" {
  local headings expected i
  headings="$(grep -E '^#{2,3} ' "$ADR")"
  expected=(
    '## Title'
    '## Status'
    '## Context'
    '## Decision'
    '### Alternatives Considered'
    '## Consequences'
    '## Compliance'
    '## Notes'
  )
  i=1
  while IFS= read -r line; do
    [ "$line" = "${expected[$((i - 1))]}" ] || {
      echo "heading $i is '$line', expected '${expected[$((i - 1))]}'" >&2
      return 1
    }
    i=$((i + 1))
  done <<< "$headings"
  [ "$i" -eq 9 ]
  [ "$(section_body "$ADR" '## Status' | awk 'NF { print; exit }')" = 'Proposed' ]
}

# ── AC-046-02 — the Decision states every load-bearing choice ─────────────

@test "AC-046-02: the Decision states the four-agent surface and solo default" {
  local body
  body="$(section_body "$ADR" '## Decision')"
  [[ "$body" == *'Four-agent surface'* ]]
  [[ "$body" == *'spec-specifier'* ]]
  [[ "$body" == *'spec-builder'* ]]
  [[ "$body" == *'spec-verifier'* ]]
  [[ "$body" == *'spec-pr-opener'* ]]
  [[ "$body" == *'one implementing agent per task'* ]]
}

@test "AC-046-02: the Decision states the split, strength, D2, and config rules" {
  local body
  body="$(section_body "$ADR" '## Decision')"
  [[ "$body" == *'standard'* ]]
  [[ "$body" == *'small'* ]]
  [[ "$body" == *'unknown'* ]]
  [[ "$body" == *'at least as strong as the implementer'* ]]
  [[ "$body" == *'strength=unverified'* ]]
  [[ "$body" == *'frontier'* ]]
  [[ "$body" == *'single'* ]]
  [[ "$body" == *'production'* ]]
  [[ "$body" == *'multi-service'* ]]
  [[ "$body" == *'D2'* ]]
  [[ "$body" == *'amends ADR 0020'* ]]
  [[ "$body" == *'capability-based'* ]]
  [[ "$body" == *'human review'* ]]
  [[ "$body" == *'gitignored'* ]]
  [[ "$body" == *'never self-assessed'* ]]
}

@test "AC-046-02: the Decision converts evidence stages and the dispatcher to scripts" {
  local body
  body="$(section_body "$ADR" '## Decision')"
  [[ "$body" == *'Mutation'* ]]
  [[ "$body" == *'deploy verification'* ]]
  [[ "$body" == *'archiving'* ]]
  [[ "$body" == *'scripts'* ]]
  [[ "$body" == *'unchanged'* ]]
  [[ "$body" == *'evidence'* ]]
  [[ "$body" == *'dispatcher'* ]]
  [[ "$body" == *'sequence'* ]]
  [[ "$body" == *'reason'* ]]
}

# ── AC-046-03 — rejected alternatives carry a pro and a con ───────────────

@test "AC-046-03: every rejected alternative has one pro and one con" {
  local term row
  for term in 'eight-stage chain' 'self-assess' 'third build agent' 'spec-pr-opener'; do
    row="$(grep -F "$term" "$ADR" | grep '^|' | head -1)"
    [ -n "$row" ] || { echo "missing alternative: $term" >&2; return 1; }
    printf '%s\n' "$row" | awk -F'|' '
      NF >= 5 && $3 !~ /^[[:space:]]*$/ && $4 !~ /^[[:space:]]*$/ { ok = 1 }
      END { exit ok ? 0 : 1 }
    ' || { echo "alternative lacks a pro or con: $term" >&2; return 1; }
  done
}

# ── AC-046-04 — consequences and the index row resolve ───────────────────

@test "AC-046-04: the index has exactly one Proposed row that resolves" {
  [ "$(grep -c '0032-one-agent-per-task.md' "$README")" -eq 1 ]
  grep -E '^\| 0031 \|' "$README" | grep -q 'Proposed'
  run bash "$GOV"
  [ "$status" -eq 0 ]
}

@test "AC-046-04: Consequences name the unchanged constraints and evidence boundary" {
  local body
  body="$(section_body "$ADR" '## Consequences')"
  [[ "$body" == *'No gate or threshold changed'* ]]
  [[ "$body" == *'No model or provider id'* ]]
  [[ "$body" == *'ADR 0020'* ]]
  [[ "$body" == *'ADR 0028'* ]]
  [[ "$body" == *'spec-pr-opener'* ]]
  [[ "$body" == *'deny list'* ]]
  [[ "$body" == *'evidence integrity'* ]]
}

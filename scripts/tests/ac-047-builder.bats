#!/usr/bin/env bats
# ac-047-builder.bats — acceptance tests for spec 047 Task 1
# (specs/047-retire-extra-pipeline-agents/20-acceptance/AC-047-spec-builder.md).
# The builder is one implementation agent: it absorbs the retired Coder and
# Refactorer duties and carries structure as a completion criterion.

load test_helper
bats_require_minimum_version 1.5.0

AGENT="$REPO_ROOT/agents/spec-builder.md"
STAGE_DOC="$REPO_ROOT/docs/spec-pipeline/builder.md"

setup() { setup_tmpdir; }
teardown() { teardown_tmpdir; }

frontmatter() {
  awk 'NR==1 && $0=="---"{f=1;next} f && $0=="---"{exit} f' "$1"
}

body() {
  awk 'NR==1 && $0=="---"{f=1;next} f && $0=="---"{f=2;next} f!=1' "$1"
}

section() { # section <heading> — body of a `## <heading>` section, whitespace-flattened
  awk -v h="## $1" '$0==h{f=1;next} /^## /{if(f)exit} f' "$AGENT" | tr '\n' ' ' | tr -s ' '
}

@test "AC-047-01 — the agent is a valid Antigravity/OpenCode subagent with no model pin" {
  [ -f "$AGENT" ]
  fm="$(frontmatter "$AGENT")"
  printf '%s\n' "$fm" | grep -qx 'name: spec-builder'
  printf '%s\n' "$fm" | grep -qx 'mode: subagent'
  printf '%s\n' "$fm" | grep -qx 'subagent: true'
  printf '%s\n' "$fm" | grep -qx 'mainAgent: false'
  printf '%s\n' "$fm" | grep -q '^tools: \['
  ! printf '%s\n' "$fm" | grep -qE '^model:[[:space:]]'
}

@test "AC-047-02 — the builder cannot read the informal spec or edit an acceptance file or a gate" {
  fm="$(frontmatter "$AGENT")"
  printf '%s\n' "$fm" | grep -qF '"specs/*/00-informal.md": deny'
  printf '%s\n' "$fm" | grep -qF '"specs/*/20-acceptance/**": deny'
  printf '%s\n' "$fm" | grep -qF '"**/check-code-principles.sh": deny'
  printf '%s\n' "$fm" | grep -qF '"**/pmd*.xml": deny'
  printf '%s\n' "$fm" | grep -qF '"**/*golangci*.yml": deny'
  printf '%s\n' "$fm" | grep -qF '"**/.eslintrc*": deny'
  for path in \
    '"scripts/check-*.sh": deny' \
    '"scripts/record-gate-run.sh": deny' \
    '"scripts/run-mutation.sh": deny' \
    '"scripts/verify-production-deploy.sh": deny' \
    '"scripts/archive-spec.sh": deny' \
    '"scripts/model-env.*": deny' \
    '"runs.jsonl": deny' \
    '"specs/*/45-decisions.md": deny'; do
    printf '%s\n' "$fm" | grep -qF -- "$path" || {
      echo "missing deny rule: $path" >&2
      return 1
    }
  done
  printf '%s\n' "$fm" | grep -qF '"git push*": deny'
  tools_line="$(printf '%s\n' "$fm" | grep '^tools:')"
  [[ "$tools_line" != *invoke_subagent* ]]
  [[ "$tools_line" != *spawn* ]]
  grep -qi 'never open the PR' "$AGENT"
  grep -qi 'never spawn helper agents' "$AGENT"
}

@test "AC-047-03 — the six required sections exist and the file stays inside the cap" {
  [ "$(wc -l < "$AGENT" | tr -d ' ')" -le 120 ]
  for h in Goal Why 'Completion criteria' Gates 'Final audit' 'Stop conditions'; do
    grep -qxF "## $h" "$AGENT" || {
      echo "missing section: ## $h" >&2
      return 1
    }
  done
  run bash "$REPO_ROOT/scripts/check-agent-line-cap.sh"
  assert_exit_code 0 "$status"
}

@test "AC-047-04 — structure is a completion criterion, not a later stage" {
  criteria="$(section 'Completion criteria')"
  [[ "$criteria" == *'Cyclomatic complexity'* ]]
  [[ "$criteria" == *'at or below 6'* ]]
  [[ "$criteria" == *'CRAP'* ]]
  [[ "$criteria" == *'Duplication'* ]]
  [[ "$criteria" == *'`production`'* ]]
  [[ "$criteria" == *'`multi-service`'* ]]
  [[ "$criteria" == *'property tests'* ]]
  [[ "$criteria" == *'scenario traceability'* ]]
  [[ "$criteria" == *'hardcoded-secrets'* ]]
  [[ "$criteria" == *'handoff'* ]]
}

@test "AC-047-05 — gate evidence comes from a script, never from prose" {
  gates="$(section 'Gates')"
  [[ "$gates" == *'scripts/check-scenario-traceability.sh'* ]]
  [[ "$gates" == *'scripts/check-code-principles.sh'* ]]
  [[ "$gates" == *'scripts/check-no-hardcoded-secrets.sh'* ]]
  [[ "$gates" == *'scripts/run-mutation.sh'* ]]
  [[ "$gates" == *'scripts/check-audit-trail.sh'* ]]
  [[ "$gates" == *'scripts/record-gate-run.sh'* ]]
  [[ "$gates" == *'Never write `PASS`'* ]]
  [[ "$gates" == *'`command:`'* ]]
  [[ "$gates" == *'`exit:`'* ]]
  [[ "$gates" == *'`at:`'* ]]
  for check in 'scenario traceability' 'full test suite' 'complexity gate' \
    'design-principles gate' 'scenario-to-behavior spot check'; do
    [[ "$gates" == *"$check"* ]] || {
      echo "gates section omits evidence block: $check" >&2
      return 1
    }
  done
  [[ "$gates" == *'no unaccounted behavior'* ]]
  [[ "$gates" == *'check-audit-trail.sh <slug>'* ]]
  [[ "$gates" == *'exit 0'* ]]
}

@test "AC-047-06 — the final audit precedes the first fix and the report has one owner" {
  audit="$(section 'Final audit')"
  [[ "$audit" == *'32-final-audit.md'* ]]
  [[ "$audit" == *'before'* ]]
  [[ "$audit" == *'## Incomplete'* ]]
  [[ "$audit" == *'## Assumed without checking'* ]]
  [[ "$audit" == *'## Not exercised'* ]]
  [[ "$audit" == *'30-report.md'* ]]
  [[ "$audit" == *'remediation record'* ]]
  [[ "$audit" == *'the phase (1 or 2) and the attempt count'* ]]
  [[ "$audit" == *'`none` when no BLOCK occurred'* ]]
  [[ "$audit" == *'carry it forward from `25-verification.md`'* ]]
  [[ "$audit" == *"orchestrator's loop summary"* ]]
  [[ "$audit" == *'never guessed or invented'* ]]
  [[ "$audit" == *'rather than fabricating'* ]]
  [[ "$audit" == *'no `25-verification.md` attempt information is present'* ]]
  [[ "$audit" == *'`Verifier strength: verified`'* ]]
  [[ "$audit" == *'`Verifier strength: unverified`'* ]]
  [[ "$audit" == *'n/a (solo)'* ]]
  [[ "$audit" == *'`## Mutation testing`'* ]]
  [[ "$audit" == *'Only `scripts/run-mutation.sh --evidence`'* ]]
  [[ "$audit" == *'survives'* ]]
  [[ "$audit" == *'compaction'* ]]
  [[ "$audit" == *'commit the audit'* ]]

  stops="$(section 'Stop conditions')"
  [[ "$stops" == *'human gate'* ]]
  [[ "$stops" == *'solo-to-split escalation'* ]]
  [[ "$stops" == *'`Risk: high`'* ]]
  [[ "$stops" == *'mandatory human'* ]]
}

@test "unit — the stage doc carries the extracted Coder and Refactorer procedure" {
  [ -f "$STAGE_DOC" ]
  grep -qF 'Acceptance tests from scenarios' "$STAGE_DOC"
  grep -qF 'Cyclomatic complexity' "$STAGE_DOC"
  grep -qF 'Duplication' "$STAGE_DOC"
  grep -qF 'Property tests' "$STAGE_DOC"
  grep -qF 'Test-lane capture' "$STAGE_DOC"
  grep -qF 'Conformance tiers' "$STAGE_DOC"
}

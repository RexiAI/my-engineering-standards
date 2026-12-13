#!/usr/bin/env bats
# ac-047-loadability.bats — acceptance tests for spec 047 Task 10
# (specs/047-retire-extra-pipeline-agents/20-acceptance/AC-047-opencode-loadability.md).
# The four pipeline agents keep one canonical prompt and gain a config-defined
# OpenCode surface with full permission parity; the gate bites on the exact
# ADR 0030 regression.

load test_helper
bats_require_minimum_version 1.5.0

GATE="$REPO_ROOT/scripts/check-agent-loading.sh"
CONFIG="$REPO_ROOT/opencode.json"
BRIDGE="$REPO_ROOT/templates/opencode.json.bridge"
ADR="$REPO_ROOT/docs/adr/0032-opencode-agent-loadability.md"
ADR_INDEX="$REPO_ROOT/docs/adr/README.md"
CI="$REPO_ROOT/.github/workflows/self-ci.yml"
AGENTS=(spec-specifier spec-builder spec-verifier spec-pr-opener)

setup() { setup_tmpdir; }
teardown() { teardown_tmpdir; }

@test "AC-047-42 — the four agents load in the pinned runtime and the probe is blocking in self-ci" {
  # the config definition OpenCode reads has no tools list
  run bash -c "python3 - '$CONFIG' <<'PY'
import json, sys
cfg = json.load(open(sys.argv[1]))
for name in ['spec-specifier','spec-builder','spec-verifier','spec-pr-opener']:
    entry = cfg['agent'][name]
    assert 'tools' not in entry, name
    assert entry['prompt'] == '{file:agents/%s.md}' % name, name
print('ok')
PY"
  [ "$status" -eq 0 ]

  # the self-ci job that installs the pinned binary runs the blocking probe
  local step
  step="$(awk '/Install pinned opencode binary and verify model env resolution/{f=1} f{print} f && /^      - name:/ && !/Install pinned/{exit}' "$CI")"
  printf '%s\n' "$step" | grep -qF 'check-agent-loading.sh --runtime'
  ! printf '%s\n' "$step" | grep -q 'continue-on-error'
  ! printf '%s\n' "$step" | grep -q 'SKIP'

  # a pinned binary on this machine is optional locally; when present, run it
  local bin=""
  for candidate in /tmp/opencode-pin/opencode /tmp/opencode-bin/opencode; do
    [ -x "$candidate" ] && bin="$candidate" && break
  done
  if [ -n "$bin" ]; then
    run bash "$GATE" --runtime "$bin"
    [ "$status" -eq 0 ]
    [[ "$output" == *"PASS AC-047-42 — spec-specifier"* ]]
    [[ "$output" == *"PASS AC-047-43 — a tools-list-only definition is not loadable"* ]]
  else
    # a missing binary is never a silent pass in the gate's required mode
    run bash "$GATE" --runtime "$TMPDIR_HELPER/absent"
    [ "$status" -eq 2 ]
  fi
}

@test "AC-047-43 — the structural gate proves loadability and bites on the negative fixture" {
  [ -x "$GATE" ]
  run bash "$GATE"
  [ "$status" -eq 0 ]

  # negative fixture: canonical tools-list agents with no OpenCode surface
  local neg="$TMPDIR_HELPER/neg"
  mkdir -p "$neg/agents" "$neg/templates"
  cp "$REPO_ROOT"/agents/*.md "$neg/agents/"
  printf '%s\n' '{"agent":{}}' > "$neg/opencode.json"
  printf '%s\n' '{"agent":{}}' > "$neg/templates/opencode.json.bridge"
  run bash "$GATE" "$neg"
  [ "$status" -eq 1 ]
  [[ "$output" == *"FAIL AC-047-44 —"* ]]

  # missing fixture is a tooling error, not a finding
  mkdir -p "$TMPDIR_HELPER/missing"
  run bash "$GATE" "$TMPDIR_HELPER/missing"
  [ "$status" -eq 2 ]

  run bash "$GATE" --self-test
  [ "$status" -eq 0 ]
  [[ "$output" == *"config-reference fixture accepted"* ]]
  [[ "$output" == *"tools-list-only definition with no OpenCode surface rejected"* ]]

  # wired into the agent-gate step without continue-on-error
  local step
  step="$(awk '/Check OpenCode agent loadability/{f=1} f{print} f && /^      - name:/ && !/Check OpenCode agent loadability/{exit}' "$CI")"
  printf '%s\n' "$step" | grep -qF './scripts/check-agent-loading.sh'
  printf '%s\n' "$step" | grep -qF './scripts/check-agent-loading.sh --self-test'
  ! printf '%s\n' "$step" | grep -q 'continue-on-error'
}

@test "AC-047-44 — one canonical prompt per agent, Antigravity still intact" {
  local name
  for name in "${AGENTS[@]}"; do
    [ -f "$REPO_ROOT/agents/$name.md" ]
    grep -qF "\"$name\"" "$CONFIG"
    grep -qF "{file:agents/$name.md}" "$CONFIG"
    grep -qF "{file:.standards/agents/$name.md}" "$BRIDGE"
    # deterministic extraction: the definition holds only the reference
    run bash -c "python3 - '$CONFIG' '$name' <<'PY'
import json, sys
entry = json.load(open(sys.argv[1]))['agent'][sys.argv[2]]
p = entry['prompt']
body = '' if p.startswith('{file:') and p.endswith('}') else p
assert body == ''
print('empty')
PY"
    [ "$status" -eq 0 ]
    [ "$output" = "empty" ]
    grep -q '^tools: \[' "$REPO_ROOT/agents/$name.md"
    grep -qx 'subagent: true' "$REPO_ROOT/agents/$name.md"
    grep -qx 'mainAgent: false' "$REPO_ROOT/agents/$name.md"
    ! grep -qE '^model:[[:space:]]' "$REPO_ROOT/agents/$name.md"
  done
  run bash "$REPO_ROOT/scripts/check-antigravity.sh"
  [ "$status" -eq 0 ]
  run bash "$REPO_ROOT/scripts/check-antigravity.sh" --self-test
  [ "$status" -eq 0 ]
  run bash "$REPO_ROOT/scripts/check-agent-models.sh"
  [ "$status" -eq 0 ]
}

@test "AC-047-45 — permission semantics survive the second surface" {
  run bash -c "python3 - '$CONFIG' <<'PY'
import json, sys
a = json.load(open(sys.argv[1]))['agent']
# verifier: T0 — only 25-verification.md may be edited, push denied
v = a['spec-verifier']['permission']
assert v['edit'] == {'specs/*/25-verification.md': 'allow', '*': 'deny'}, v['edit']
assert v['bash']['git push*'] == 'deny'
# pr-opener is the only ask-push agent
asks = [n for n, e in a.items() if (e.get('permission', {}).get('bash', {}) or {}).get('git push*') == 'ask']
assert asks == ['spec-pr-opener'], asks
# builder: implementation allowed, acceptance/gates denied
b = a['spec-builder']['permission']['edit']
assert b['*'] == 'allow'
for deny in ['specs/*/20-acceptance/**', 'scripts/check-*.sh', 'scripts/record-gate-run.sh',
             'scripts/run-mutation.sh', 'scripts/verify-production-deploy.sh', 'scripts/archive-spec.sh',
             'runs.jsonl', 'specs/*/45-decisions.md']:
    assert b[deny] == 'deny', deny
# specifier confined to specs/**
assert a['spec-specifier']['permission']['edit'] == {'specs/**': 'allow', '*': 'deny'}
print('ok')
PY"
  [ "$status" -eq 0 ]
  run bash "$REPO_ROOT/scripts/check-governance.sh"
  [ "$status" -eq 0 ]
}

@test "AC-047-46 — the dual-surface decision is recorded and the gates stay green" {
  [ -f "$ADR" ]
  grep -qx '## Status' "$ADR"
  grep -qx 'Proposed' "$ADR"
  local h
  for h in Title Status Context Decision 'Alternatives Considered' Consequences Compliance Notes; do
    grep -qxE "##+ $h" "$ADR" || { echo "ADR missing $h" >&2; return 1; }
  done
  [ "$(awk '/^### Alternatives Considered/{f=1;next} f && /^\| /{n++} f && /^## /{exit} END{print n+0}' "$ADR")" -ge 3 ]
  [ "$(grep -c '^| 0032 |' "$ADR_INDEX")" -eq 1 ]
  grep -F '| 0032 |' "$ADR_INDEX" | grep -q 'Proposed'
  grep -F '| 0030 |' "$ADR_INDEX" | grep -q 'amended by 0032'
  # the amended-by number resolves to the new file
  [ -f "$REPO_ROOT/docs/adr/0032-opencode-agent-loadability.md" ]

  run bash "$REPO_ROOT/scripts/check-governance.sh"
  [ "$status" -eq 0 ]
  run bash "$REPO_ROOT/scripts/check-gate-consistency.sh"
  [ "$status" -eq 0 ]
  run bash "$REPO_ROOT/scripts/check-model-env.sh"
  [ "$status" -eq 0 ]
}

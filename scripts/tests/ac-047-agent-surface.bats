#!/usr/bin/env bats
# ac-047-agent-surface.bats — acceptance tests for spec 047 Task 2
# (specs/047-retire-extra-pipeline-agents/20-acceptance/AC-047-agent-retirement.md).
# The surviving cast, the model roster, the push/edit boundaries, and the
# retirement map are one contract; this suite asserts them together.

load test_helper
bats_require_minimum_version 1.5.0

AGENTS="$REPO_ROOT/agents"
GOV="$REPO_ROOT/docs/GOVERNANCE.md"
VARS="$REPO_ROOT/scripts/model-env.vars.sh"
MAP="$REPO_ROOT/docs/spec-pipeline/retired-agent-map.md"
RETIRED=(spec-coder spec-refactorer spec-mutation-runner spec-deployer spec-ux spec-verifier spec-pr-opener spec-pipeline)
SURVIVING=(spec-specifier spec-builder)

setup() { setup_tmpdir; }
teardown() { teardown_tmpdir; }

frontmatter() { awk 'NR==1 && $0=="---"{f=1;next} f && $0=="---"{exit} f' "$1"; }

# edit_block <file> — the permission.edit body of an agent file.
edit_block() {
  frontmatter "$1" | awk '/^  edit:/{f=1;next} f && /^  [a-z]/{exit} f'
}

bash_block() {
  frontmatter "$1" | awk '/^  bash:/{f=1;next} f && /^  [a-z]/{exit} f'
}

@test "AC-047-07 — the five retired agent files are gone" {
  local a
  for a in "${RETIRED[@]}"; do
    [ ! -e "$AGENTS/$a.md" ] || {
      echo "agents/$a.md still exists" >&2
      return 1
    }
  done
}

@test "AC-047-08 — the surviving stage surface, model roster, and governance table agree" {
  # stage agents exactly the two survivors under ADR 0035
  mapfile -t spec_files < <(cd "$AGENTS" && ls spec-*.md | sed 's/\.md$//' | sort)
  [ "${#spec_files[@]}" -eq 2 ]
  for a in "${SURVIVING[@]}"; do
    [ -f "$AGENTS/$a.md" ] || { echo "missing agents/$a.md" >&2; return 1; }
  done

  # roster: exact three agents and vars, in agent-table order, one var per agent
  run bash -c "source '$VARS'; printf '%s\n' \"\${MODEL_ENV_AGENTS[*]}\""
  [ "$output" = "spec-specifier spec-builder pr-review" ]
  run bash -c "source '$VARS'; printf '%s\n' \"\${MODEL_ENV_VARS[*]}\""
  [ "$output" = "SPEC_SPECIFIER_MODEL SPEC_BUILDER_MODEL SPEC_PR_REVIEW_MODEL" ]
  run bash -c "source '$VARS'; for i in \"\${!MODEL_ENV_AGENTS[@]}\"; do [ \"\$(model_env_var_for_agent \"\${MODEL_ENV_AGENTS[\$i]}\")\" = \"\${MODEL_ENV_VARS[\$i]}\" ] || exit 1; done; echo ALIGNED"
  [ "$output" = "ALIGNED" ]
  local a
  for a in "${RETIRED[@]}"; do
    run bash -c "source '$VARS'; printf '[%s]' \"\$(model_env_var_for_agent $a)\""
    [ "$output" = "[]" ]
  done
  run bash -c "source '$VARS'; for a in \"\${MODEL_ENV_PLUS_AGENTS[@]}\"; do printf '%s\n' \"\${MODEL_ENV_AGENTS[@]}\" | grep -qx \"\$a\" || exit 1; done; echo SUBSET"
  [ "$output" = "SUBSET" ]

  # opencode.json / bridge / example: same three-agent roster
  local f
  for f in "$REPO_ROOT/opencode.json" "$REPO_ROOT/templates/opencode.json.bridge"; do
    for a in "${SURVIVING[@]}" pr-review; do
      grep -q "\"$a\"" "$f" || { echo "$f missing $a" >&2; return 1; }
    done
    for a in "${RETIRED[@]}"; do
      ! grep -q "\"$a\"" "$f" || { echo "$f names retired $a" >&2; return 1; }
    done
  done
  for var in SPEC_SPECIFIER_MODEL SPEC_BUILDER_MODEL SPEC_PR_REVIEW_MODEL; do
    grep -q "^$var=" "$REPO_ROOT/config/model.local.env.example" || {
      echo "example missing $var" >&2
      return 1
    }
  done
  [ "$(grep -cE '^SPEC_[A-Z_]+_MODEL=' "$REPO_ROOT/config/model.local.env.example")" -eq 3 ]
  for var in SPEC_UX_MODEL SPEC_CODER_MODEL SPEC_REFACTORER_MODEL SPEC_MUTATION_RUNNER_MODEL SPEC_DEPLOYER_MODEL; do
    ! grep -rq "$var" "$REPO_ROOT/opencode.json" "$REPO_ROOT/templates/opencode.json.bridge" \
      "$REPO_ROOT/config/model.local.env.example" "$AGENTS" "$REPO_ROOT/commands" \
      "$REPO_ROOT/scripts/model-env.vars.sh" "$REPO_ROOT/scripts/model-env.selftest.sh" \
      "$REPO_ROOT/scripts/model-env.runtime-check.sh" \
      "$REPO_ROOT/docs/spec-pipeline/model-config.md" || {
      echo "retired seat $var still referenced" >&2
      return 1
    }
  done
  for var in SPEC_VERIFIER_MODEL SPEC_PR_OPENER_MODEL SPEC_PIPELINE_MODEL; do
    ! grep -rq "$var" "$REPO_ROOT/opencode.json" "$REPO_ROOT/templates/opencode.json.bridge" \
      "$REPO_ROOT/config/model.local.env.example" "$AGENTS" "$REPO_ROOT/commands" \
      "$REPO_ROOT/scripts/model-env.vars.sh" \
      "$REPO_ROOT/docs/spec-pipeline/model-config.md" || {
      echo "retired seat $var still referenced" >&2
      return 1
    }
  done

  # embedded fixture tables list the surviving roster
  for f in "$REPO_ROOT/scripts/model-env.selftest.sh" "$REPO_ROOT/scripts/model-env.runtime-check.sh"; do
    for a in "${SURVIVING[@]}"; do
      grep -q "\"$a\"" "$f" || { echo "$f fixture missing $a" >&2; return 1; }
    done
    ! grep -q '"spec-ux"' "$f" || { echo "$f fixture still has spec-ux" >&2; return 1; }
  done

  # governance table: one row per surviving agent, no retired row
  local table
  table="$(awk '/^### Agent-to-tier mapping/{f=1;next} f && /^No agent is mapped to T3/{exit} f' "$GOV")"
  for a in "${SURVIVING[@]}"; do
    printf '%s\n' "$table" | grep -qF "| \`$a\` |" || {
      echo "governance table missing $a" >&2
      return 1
    }
  done
  for a in "${RETIRED[@]}"; do
    ! printf '%s\n' "$table" | grep -qF "| \`$a\` |" || {
      echo "governance table still has $a" >&2
      return 1
    }
  done
  printf '%s\n' "$table" | grep -F '| `spec-builder` |' | grep -q 'T1'
  printf '%s\n' "$table" | grep -F '| `spec-specifier` |' | grep -q 'T1'
}

@test "AC-047-09 — no LLM agent may push, and no catch-all git allow remains (scripts/open-spec-pr.sh owns push)" {
  local a fm
  for a in spec-specifier spec-builder; do
    fm="$(frontmatter "$AGENTS/$a.md")"
    printf '%s\n' "$fm" | grep -qF '"git push*": deny' || {
      echo "$a does not deny git push" >&2
      return 1
    }
    ! printf '%s\n' "$fm" | grep -qF '"git *": allow' || {
      echo "$a keeps a catch-all git allow" >&2
      return 1
    }
  done
  ! grep -q '"git push\*": ask' "$AGENTS"/spec-*.md
  ! grep -q '"git push\*": allow' "$AGENTS"/spec-*.md
  [ -x "$REPO_ROOT/scripts/open-spec-pr.sh" ]
}

@test "AC-047-10 — only the builder may edit production code without confirmation" {
  local a f
  for f in "$AGENTS"/spec-*.md; do
    a="$(basename "$f" .md)"
    if [ "$a" = spec-builder ]; then
      edit_block "$f" | grep -qE '^\s*"\*": allow' || {
        echo "spec-builder must allow implementation edits" >&2
        return 1
      }
    else
      ! edit_block "$f" | grep -qE '^\s*"\*": allow' || {
        echo "$a must not allow edits outside specs/" >&2
        return 1
      }
    fi
  done
  edit_block "$AGENTS/spec-specifier.md" | grep -qF '"specs/**": allow'
  edit_block "$AGENTS/spec-specifier.md" | grep -qF '"*": deny'
  run bash "$REPO_ROOT/scripts/check-governance.sh" "$REPO_ROOT"
  [ "$status" -eq 0 ]
  [[ "$output" == *"spec-builder denies every gate and evidence path"* ]]
}

@test "AC-047-11 — no compatibility shim resurrects a retired role" {
  local a
  for a in "${RETIRED[@]}"; do
    ! (grep -rn "\\b$a\\b" "$AGENTS" "$REPO_ROOT/commands" | grep -v 'docs/spec-pipeline/') || {
      echo "retired name $a still cited" >&2
      return 1
    }
  done
  for f in "$AGENTS"/spec-*.md; do
    ! grep -qE "^name: (${RETIRED[*]// /|})$" "$f"
  done

  # the map lists every impacted suite and the deleted one's coverage
  [ -f "$MAP" ]
  local suite
  for suite in model-env.vars.bats check-model-env.bats \
    ac-031-model-credential-wiring.bats ac-031-orchestration-compliance.bats \
    ac-031-spec-deployer-agent.bats ac-031-non-frontend-skip.bats \
    ac-031-phase3-budget-routing.bats ac-031-pipeline-doc-rewrite.bats \
    ac-038-trimmed-agents.bats ac-039-lite-mode.bats ac-039-lite-wiring.bats \
    ac-041-doc-section-refs.bats ac-041-model-effort.bats ac-042-repo-config.bats \
    antigravity.bats check-pr-review.bats check-stop-and-ask-matrix.bats \
    judgment-preflight.bats typed-judgment-integration.bats; do
    grep -qF "$suite" "$MAP" || { echo "map omits $suite" >&2; return 1; }
  done
  grep -qF 'AC-031-01' "$MAP"
  grep -qF 'AC-031-05' "$MAP"
  grep -qi 'Coverage moved' "$MAP"
  [ ! -e "$REPO_ROOT/scripts/tests/ac-031-spec-deployer-agent.bats" ]
}

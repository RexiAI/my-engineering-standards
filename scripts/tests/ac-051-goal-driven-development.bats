#!/usr/bin/env bats
# ac-051-goal-driven-development.bats — acceptance and unit tests for spec 051
# (specs/051-goal-driven-development/20-acceptance/*).

load test_helper
bats_require_minimum_version 1.5.0

ADR="$REPO_ROOT/docs/adr/0036-goal-driven-pipeline-mode.md"
ADR_INDEX="$REPO_ROOT/docs/adr/README.md"
GOAL_DOC="$REPO_ROOT/docs/spec-pipeline/goal-contract.md"
INDEX="$REPO_ROOT/docs/SPEC_PIPELINE.md"
SPECIFIER_STAGE="$REPO_ROOT/docs/spec-pipeline/specifier.md"
SPECIFIER_AGENT="$REPO_ROOT/agents/spec-specifier.md"
GOAL_TEMPLATE="$REPO_ROOT/templates/GOAL.md"
VERIFY_TEMPLATE="$REPO_ROOT/templates/goal-verify.sh"
BUILDER_DOC="$REPO_ROOT/docs/spec-pipeline/builder.md"
AUDIT_DOC="$REPO_ROOT/docs/spec-pipeline/audit-contract.md"
BUILDER_AGENT="$REPO_ROOT/agents/spec-builder.md"
GATE="$REPO_ROOT/scripts/check-goal-contract.sh"
ARCHIVE="$REPO_ROOT/scripts/archive-spec.sh"

setup() { setup_tmpdir; }
teardown() { teardown_tmpdir; }

heading_order() { # heading_order <file> <heading...> — asserts each heading in order
  local file="$1"; shift
  local prev=0 h line
  for h in "$@"; do
    line="$(grep -nE "^#{2,3} ${h}\$" "$file" | head -1 | cut -d: -f1)"
    [ -n "$line" ] || { echo "missing heading '## $h' in $file" >&2; return 1; }
    [ "$line" -gt "$prev" ] || { echo "heading '## $h' out of order in $file" >&2; return 1; }
    prev="$line"
  done
}

# seed_valid_goal_spec <specs_dir> <slug> — writes a valid goal contract and report.
seed_valid_goal_spec() {
  local specs_dir="$1" slug="$2" d="$1/$2"
  mkdir -p "$d"
  cat > "$d/12-goal.md" <<'EOF'
# 12-goal.md — sample

## Goal
Baseline: 420 ms. Target: below 200 ms.

## Verification
Exact command: `bash scripts/goal-verify.sh`
Verifier path: scripts/goal-verify.sh
Fixed fixture/dataset: `tests/fixtures/data.json`
Success token: `GOAL MET`
Failure token: `NOT YET`

## Guard metrics
- `true` stays green

## Fences

```
scripts/goal-verify.sh
tests/
```

## Budget
Max attempts: 30
Stall rule: 5 consecutive non-improving attempts
Stop-and-report on exhaustion.

## Delivery
Metric before: 420 ms
Metric after: 150 ms
Kept attempts: 1
Discarded attempts: 0
EOF
  cat > "$d/30-report.md" <<'EOF'
# Report

## Goal
Baseline: 420 ms p95
Final metric: 150 ms p95
Attempt count: 2
Kept attempts: 1
Discarded attempts: 1
Final verifier output: GOAL MET
EOF
}

# setup_main_repo <dir> — temp git repo on branch main (gate base-ref default).
setup_main_repo() {
  local dir="$1"
  mkdir -p "$dir"
  git -C "$dir" init -q -b main
  git -C "$dir" config user.email "test@example.com"
  git -C "$dir" config user.name "Test"
}

# seed_archive_repo <slug> <goal:yes|no> — a finished spec in a scratch repo.
seed_archive_repo() {
  local slug="$1" goal="$2" repo="$TMPDIR_HELPER/repo" spec="$TMPDIR_HELPER/repo/specs/$1"
  mkdir -p "$spec/20-acceptance"
  printf '# informal\n\nthe ask\n' > "$spec/00-informal.md"
  printf '# tasks\n\ntask list\n' > "$spec/10-tasks.md"
  printf '# verification\n\nverdict\n' > "$spec/25-verification.md"
  printf '# report\n\ngates green\n' > "$spec/30-report.md"
  printf 'Verdict: SKIP\nReason: non-frontend lane\n' > "$spec/40-deploy.md"
  printf '## AC-900-01: scenario one\n\nGiven/When/Then\n' > "$spec/20-acceptance/AC-900-01.md"
  if [ "$goal" = "yes" ]; then
    seed_valid_goal_spec "$repo/specs" "$slug"
    mkdir -p "$spec/50-attempts"
    printf 'Strategy: baseline-sentinel\nMetric before: 420\nMetric after: 380\nDecision: kept\nFiles touched: src/a.js\n\nDiff:\n```\n+sentinel\n```\n' \
      > "$spec/50-attempts/01-first-try.md"
    printf 'Strategy: second-sentinel\nMetric before: 380\nMetric after: 390\nDecision: discarded\nFiles touched: src/b.js\n\nDiff:\n```\n+reverted\n```\n' \
      > "$spec/50-attempts/02-second-try.md"
  fi
  if [ ! -d "$repo/.git" ]; then
    git -C "$repo" init -q
    git -C "$repo" config user.email "test@example.com"
    git -C "$repo" config user.name "Test"
  fi
  git -C "$repo" add -A
  git -C "$repo" commit -qm "seed $slug"
}

@test "AC-051-01 — ADR follows the template and is indexed" {
  [ -f "$ADR" ]
  heading_order "$ADR" "Title" "Status" "Context" "Decision" "Alternatives Considered" "Consequences" "Compliance" "Notes"
  [ "$(md_section "$ADR" '## Status' | tr -d '[:space:]')" = "Proposed" ]
  grep -E '^\| 0036 \|' "$ADR_INDEX" | grep -qF '0036-goal-driven-pipeline-mode.md'
  grep -E '^\| 0036 \|' "$ADR_INDEX" | grep -qF 'Proposed'
}

@test "AC-051-02 — ADR Decision states the integration contract" {
  local decision
  decision="$(md_section "$ADR" '## Decision' | tr '\n' ' ' | tr -s ' ')"
  [[ "$decision" == *"SDD outside, GDD inside"* ]]
  [[ "$decision" == *"specs/NNN-slug/12-goal.md"* ]]
  [[ "$decision" == *"specs/NNN-slug/50-attempts/"* ]]
  [[ "$decision" == *"30 attempts"* ]]
  [[ "$decision" == *"5 consecutive non-improving attempts"* ]]
  [[ "$decision" == *"independent"* ]]
  [[ "$decision" == *"max-3"* ]]
  [[ "$decision" == *"Phase 1/2/3"* ]]
  [[ "$decision" == *"goal-contract"* ]]
  [[ "$decision" == *"may not edit"* ]]
  [[ "$decision" == *"12-goal.md"* ]]
  [[ "$decision" == *"verifier"* ]]
  [[ "$decision" == *"fenced paths"* ]]
  [[ "$decision" == *"human gate"* ]]
  [[ "$decision" == *"human PR review"* ]]
  [[ "$decision" == *"no-auto-merge"* ]]
}

@test "AC-051-03 — ADR considers the deferred alternatives" {
  local alts
  alts="$(md_section "$ADR" '### Alternatives Considered')"
  printf '%s\n' "$alts" | grep -qi 'standalone `/goal` skill'
  printf '%s\n' "$alts" | grep -qi 'loop-engineering L2'
  printf '%s\n' "$alts" | grep -qi 'eval-driven hillclimb'
  printf '%s\n' "$alts" | grep -qi 'docs-only explainer'
  [ "$(printf '%s\n' "$alts" | grep -c '^|' )" -ge 6 ]
  printf '%s\n' "$alts" | grep '^|' | tail -n +3 | while IFS= read -r row; do
    [ -n "$(printf '%s' "$row" | awk -F'|' '{gsub(/^[ \t]+|[ \t]+$/,"",$3); print $3}')" ] || exit 1
    [ -n "$(printf '%s' "$row" | awk -F'|' '{gsub(/^[ \t]+|[ \t]+$/,"",$4); print $4}')" ] || exit 1
  done
}

@test "AC-051-04 — Contract doc states the command test and emission rule" {
  local flat
  flat="$(tr '\n' ' ' < "$GOAL_DOC" | tr -s ' ')"
  [[ "$flat" == *"emits \`12-goal.md\` only when a yes/no verifier command can be written"* ]]
  [[ "$flat" == *"omits \`12-goal.md\` and uses SDD"* ]]
  [[ "$flat" == *"never invents a verifier or a goal"* ]]
}

@test "AC-051-05 — Contract doc defines the six sections and tokens" {
  heading_order "$GOAL_DOC" "Goal" "Verification" "Guard metrics" "Fences" "Budget" "Delivery"
  grep -qF 'Verifier path:' "$GOAL_DOC"
  grep -qF 'GOAL MET' "$GOAL_DOC"
  grep -qF 'NOT YET' "$GOAL_DOC"
  grep -qF 'one path or glob per line' "$GOAL_DOC"
  grep -qF '30' "$GOAL_DOC"
  grep -qF '5 consecutive non-improving attempts' "$GOAL_DOC"
  grep -qi 'stop-and-report on exhaustion' "$GOAL_DOC"
  grep -qi 'before/after metric' "$GOAL_DOC"
  grep -qi 'kept/discarded attempts' "$GOAL_DOC"
}

@test "AC-051-06 — Artifact layout lists the goal artifacts" {
  local layout shared
  layout="$(md_section "$INDEX" '## Artifact layout')"
  printf '%s\n' "$layout" | grep -qF '12-goal.md'
  printf '%s\n' "$layout" | grep -qi 'optional Stage 1 goal contract'
  printf '%s\n' "$layout" | grep -qF '50-attempts/'
  printf '%s\n' "$layout" | grep -qi 'one markdown file per attempt'
  shared="$(md_section "$INDEX" '## Stage files')"
  printf '%s\n' "$shared" | grep -qF 'docs/spec-pipeline/goal-contract.md'
}

@test "AC-051-07 — Specifier stage and agent carry the emission rule" {
  grep -qF '12-goal.md' "$SPECIFIER_STAGE"
  grep -qi 'yes/no verifier command' "$SPECIFIER_STAGE"
  grep -qF '## Goal' "$SPECIFIER_STAGE"
  grep -qF '## Verification' "$SPECIFIER_STAGE"
  grep -qF '## Fences' "$SPECIFIER_STAGE"
  grep -qF '## Budget' "$SPECIFIER_STAGE"
  grep -qF '## Delivery' "$SPECIFIER_STAGE"
  grep -qF '20-acceptance/' "$SPECIFIER_STAGE"
  grep -qF '12-goal.md' "$SPECIFIER_AGENT"
  grep -qi 'yes/no verifier command' "$SPECIFIER_AGENT"
  run bash "$REPO_ROOT/scripts/check-agent-line-cap.sh"
  [ "$status" -eq 0 ]
}

@test "AC-051-08 — GOAL template carries the required shape" {
  heading_order "$GOAL_TEMPLATE" "Goal" "Verification" "Guard metrics" "Fences" "Budget" "Delivery"
  grep -qi 'baseline' "$GOAL_TEMPLATE"
  grep -qi 'Exact command' "$GOAL_TEMPLATE"
  grep -qF 'Verifier path:' "$GOAL_TEMPLATE"
  grep -qF 'GOAL MET' "$GOAL_TEMPLATE"
  grep -qF 'NOT YET' "$GOAL_TEMPLATE"
  grep -qi 'guard' "$GOAL_TEMPLATE"
  grep -qi 'Metric before' "$GOAL_TEMPLATE"
  grep -qi 'Kept attempts' "$GOAL_TEMPLATE"
  awk '/^## Fences/{f=1} f && /^```/{n++; next} f && n==1 && /^scripts\//{found=1} f && /^## Budget/{exit} END{exit !found}' "$GOAL_TEMPLATE"
  grep -qF '30' "$GOAL_TEMPLATE"
  grep -qF '5 consecutive non-improving attempts' "$GOAL_TEMPLATE"
}

@test "AC-051-09 — Verifier template checks fences and guards before the metric" {
  [ "$(sed -n '1p' "$VERIFY_TEMPLATE")" = "#!/usr/bin/env bash" ]
  grep -q '^set -euo pipefail$' "$VERIFY_TEMPLATE"
  local lfence lguard lmetric
  lfence="$(grep -n '^check_fences$' "$VERIFY_TEMPLATE" | tail -1 | cut -d: -f1)"
  lguard="$(grep -n '^check_guards$' "$VERIFY_TEMPLATE" | tail -1 | cut -d: -f1)"
  lmetric="$(grep -n '^check_primary_metric$' "$VERIFY_TEMPLATE" | tail -1 | cut -d: -f1)"
  [ -n "$lfence" ] && [ -n "$lguard" ] && [ -n "$lmetric" ]
  [ "$lfence" -lt "$lguard" ]
  [ "$lguard" -lt "$lmetric" ]

  local repo="$TMPDIR_HELPER/gv-fence"
  mkdir -p "$repo/tests"
  git -C "$repo" init -q -b main
  git -C "$repo" config user.email "t@example.com"
  git -C "$repo" config user.name "T"
  printf 'base\n' > "$repo/tests/tracked.txt"
  git -C "$repo" add -A
  git -C "$repo" commit -qm base
  printf 'changed\n' > "$repo/tests/tracked.txt"
  local guard_marker="$TMPDIR_HELPER/guard-ran" metric_marker="$TMPDIR_HELPER/metric-ran"
  run bash -c "cd '$repo' && FENCED_PATHS='tests/' GUARD_COMMANDS='touch $guard_marker' METRIC_CMD='touch $metric_marker; echo 1' bash '$VERIFY_TEMPLATE'"
  [ "$status" -ne 0 ]
  [[ "$output" == *"FAIL:"* ]]
  [ ! -e "$guard_marker" ]
  [ ! -e "$metric_marker" ]

  local repo2="$TMPDIR_HELPER/gv-guard"
  mkdir -p "$repo2"
  git -C "$repo2" init -q -b main
  git -C "$repo2" config user.email "t@example.com"
  git -C "$repo2" config user.name "T"
  printf 'base\n' > "$repo2/file.txt"
  git -C "$repo2" add -A
  git -C "$repo2" commit -qm base
  run bash -c "cd '$repo2' && FENCED_PATHS='never/match' GUARD_COMMANDS='exit 1' METRIC_CMD='touch $metric_marker; echo 1' bash '$VERIFY_TEMPLATE'"
  [ "$status" -ne 0 ]
  [[ "$output" == *"FAIL: guard metric failed"* ]]
  [ ! -e "$metric_marker" ]
}

@test "AC-051-10 — Verifier template reports goal state with exit code" {
  local repo="$TMPDIR_HELPER/gv-metric"
  mkdir -p "$repo"
  git -C "$repo" init -q -b main
  git -C "$repo" config user.email "t@example.com"
  git -C "$repo" config user.name "T"
  printf 'base\n' > "$repo/file.txt"
  git -C "$repo" add -A
  git -C "$repo" commit -qm base
  run bash -c "cd '$repo' && FENCED_PATHS='never/match' GUARD_COMMANDS='true' METRIC_CMD='echo 150' THRESHOLD='200' bash '$VERIFY_TEMPLATE'"
  [ "$status" -eq 0 ]
  [[ "$output" == *"GOAL MET"* ]]
  run bash -c "cd '$repo' && FENCED_PATHS='never/match' GUARD_COMMANDS='true' METRIC_CMD='echo 250' THRESHOLD='200' bash '$VERIFY_TEMPLATE'"
  [ "$status" -ne 0 ]
  [[ "$output" == *"NOT YET"* ]]
}

@test "AC-051-11 — Builder runs the bounded keep-or-discard loop" {
  local section
  section="$(md_section "$BUILDER_DOC" '## Goal loop (when `12-goal.md` exists)' | tr '\n' ' ' | tr -s ' ')"
  [[ "$section" == *"run its verifier once before edits to capture the baseline"* ]]
  [[ "$section" == *"change code, run the verifier"* ]]
  [[ "$section" == *"keep the change only when the primary metric improves and guard metrics stay green"* ]]
  [[ "$section" == *"discard it and restore the pre-attempt state from the attempt's saved diff"* ]]
  [[ "$section" == *"Log every attempt"* ]]
  [[ "$section" == *"never edits \`12-goal.md\`, the verifier command/script, fenced paths, or guard-metric tests"* ]]
}

@test "AC-051-12 — Stop conditions and independent budget" {
  local section
  section="$(md_section "$BUILDER_DOC" '## Goal loop (when `12-goal.md` exists)' | tr '\n' ' ' | tr -s ' ')"
  [[ "$section" == *"Stop on \`GOAL MET\`, after \`30\` attempts, or after \`5\` consecutive non-improving attempts, whichever comes first"* ]]
  [[ "$section" == *"Exhaustion stops the loop and reports; it never continues automatically"* ]]
  [[ "$section" == *"independent of and does not consume the max-3 Phase 1/2/3 gate-failure remediation budgets"* ]]
}

@test "AC-051-13 — Attempt records are one markdown file per attempt" {
  local section
  section="$(md_section "$BUILDER_DOC" '## Goal loop (when `12-goal.md` exists)' | tr '\n' ' ' | tr -s ' ')"
  [[ "$section" == *"specs/NNN-slug/50-attempts/NN-<slug>.md"* ]]
  [[ "$section" == *"two-digit zero-padded attempt number, lowercase kebab slug"* ]]
  [[ "$section" == *"\`Strategy:\`"* ]]
  [[ "$section" == *"\`Metric before:\`"* ]]
  [[ "$section" == *"\`Metric after:\`"* ]]
  [[ "$section" == *"\`Decision:\` (\`kept\` or \`discarded\`)"* ]]
  [[ "$section" == *"\`Files touched:\`"* ]]
  [[ "$section" == *"\`Diff:\` fenced block"* ]]
  [[ "$section" == *"empty block when the attempt changed no tracked file"* ]]
  [[ "$section" == *"Restore the pre-attempt state from that saved diff"* ]]
  [[ "$section" == *"A new attempt adds a new file; an existing attempt file is never overwritten"* ]]
}

@test "AC-051-14 — Report carries the goal evidence" {
  grep -qF '`30-report.md` carries a `## Goal` section' "$BUILDER_DOC"
  grep -qF '`30-report.md` requires a `## Goal` section' "$AUDIT_DOC"
  local term
  for term in baseline "final metric" "attempt count" "kept/discarded counts" "final verifier output"; do
    grep -qF "$term" "$BUILDER_DOC" || { echo "builder.md missing '$term'" >&2; return 1; }
    grep -qF "$term" "$AUDIT_DOC" || { echo "audit-contract.md missing '$term'" >&2; return 1; }
  done
}

@test "AC-051-15 — Builder permissions and prompt cap" {
  local fm
  fm="$(awk 'NR==1 && $0=="---"{f=1;next} f && $0=="---"{exit} f' "$BUILDER_AGENT")"
  printf '%s\n' "$fm" | grep -qF '"specs/*/12-goal.md": deny'
  printf '%s\n' "$fm" | grep -qF '"**/goal-verify*": deny'
  ! printf '%s\n' "$fm" | grep -qE '"specs/\*/50-attempts/\*\*": deny'
  grep -qF '"specs/*/12-goal.md": "deny"' "$REPO_ROOT/opencode.json"
  grep -qF '"**/goal-verify*": "deny"' "$REPO_ROOT/opencode.json"
  ! grep -qE '"specs/\*/50-attempts/\*\*": "deny"' "$REPO_ROOT/opencode.json"
  grep -qiF 'goal loop' "$BUILDER_AGENT"
  grep -qF 'never edits `12-goal.md`' "$BUILDER_AGENT"
  run bash "$REPO_ROOT/scripts/check-agent-line-cap.sh"
  [ "$status" -eq 0 ]
}

@test "AC-051-16 — Gate is a no-op without a goal contract" {
  [ -x "$GATE" ]
  mkdir -p "$TMPDIR_HELPER/specs/900-none"
  run bash "$GATE" 900-none "$TMPDIR_HELPER/specs"
  [ "$status" -eq 0 ]
  [[ "$output" == *"No goal contract to check"* ]]
}

@test "AC-051-17 — Gate rejects a malformed goal contract" {
  local specs="$TMPDIR_HELPER/specs"
  local slug="900-bad"

  # missing required section
  seed_valid_goal_spec "$specs" "$slug"
  sed -i '/^## Delivery$/,$d' "$specs/$slug/12-goal.md"
  run bash "$GATE" "$slug" "$specs"
  [ "$status" -eq 1 ]
  [[ "$output" == *"FAIL"* ]]

  # missing Verifier path line
  seed_valid_goal_spec "$specs" "$slug"
  sed -i '/^Verifier path:/d' "$specs/$slug/12-goal.md"
  run bash "$GATE" "$slug" "$specs"
  [ "$status" -eq 1 ]
  [[ "$output" == *"Verifier path"* ]]

  # verifier path not listed in Fences
  seed_valid_goal_spec "$specs" "$slug"
  sed -i 's/^scripts\/goal-verify\.sh$/scripts\/other-verify.sh/' "$specs/$slug/12-goal.md"
  run bash "$GATE" "$slug" "$specs"
  [ "$status" -eq 1 ]
  [[ "$output" == *"not listed in Fences"* ]]

  # missing NOT YET token
  seed_valid_goal_spec "$specs" "$slug"
  sed -i '/NOT YET/d' "$specs/$slug/12-goal.md"
  run bash "$GATE" "$slug" "$specs"
  [ "$status" -eq 1 ]
  [[ "$output" == *"NOT YET"* ]]

  # empty Fences block
  seed_valid_goal_spec "$specs" "$slug"
  python3 - "$specs/$slug/12-goal.md" <<'PY'
import sys
p = sys.argv[1]
s = open(p).read()
start = s.index("## Fences")
end = s.index("## Budget")
s = s[:start] + "## Fences\n\n```\n```\n\n" + s[end:]
open(p, "w").write(s)
PY
  run bash "$GATE" "$slug" "$specs"
  [ "$status" -eq 1 ]
  [[ "$output" == *"Fences"* ]]

  # Budget lacks attempt cap and stall rule
  seed_valid_goal_spec "$specs" "$slug"
  python3 - "$specs/$slug/12-goal.md" <<'PY'
import sys
p = sys.argv[1]
s = open(p).read()
start = s.index("## Budget")
end = s.index("## Delivery")
s = s[:start] + "## Budget\n\nNo limits recorded.\n\n" + s[end:]
open(p, "w").write(s)
PY
  run bash "$GATE" "$slug" "$specs"
  [ "$status" -eq 1 ]
  [[ "$output" == *"attempt cap"* ]]
  [[ "$output" == *"stall rule"* ]]

  # attempt record missing label and invalid Decision
  seed_valid_goal_spec "$specs" "$slug"
  mkdir -p "$specs/$slug/50-attempts"
  printf 'Strategy: s\nMetric before: 1\nMetric after: 2\nDecision: maybe\nFiles touched: a\n' \
    > "$specs/$slug/50-attempts/01-bad.md"
  run bash "$GATE" "$slug" "$specs"
  [ "$status" -eq 1 ]
  [[ "$output" == *"Decision"* ]]

  # 30-report.md without a ## Goal section (isolated from the bad attempt above)
  seed_valid_goal_spec "$specs" "$slug"
  rm -rf "$specs/$slug/50-attempts"
  printf '# Report\n\nAll gates green.\n' > "$specs/$slug/30-report.md"
  run bash "$GATE" "$slug" "$specs"
  [ "$status" -eq 1 ]
  [[ "$output" == *"## Goal"* ]]
}

@test "AC-051-18 — Gate checks fences before passing and fails closed without a base" {
  local repo="$TMPDIR_HELPER/fence-repo"
  mkdir -p "$repo/tests" "$repo/specs/900-goal"
  git -C "$repo" init -q -b main
  git -C "$repo" config user.email "t@example.com"
  git -C "$repo" config user.name "T"
  printf 'base\n' > "$repo/tests/base.txt"
  mkdir -p "$repo/scripts"
  printf '#!/usr/bin/env bash\nexit 0\n' > "$repo/scripts/goal-verify.sh"
  chmod +x "$repo/scripts/goal-verify.sh"
  seed_valid_goal_spec "$repo/specs" "900-goal"
  git -C "$repo" add -A
  git -C "$repo" commit -qm base

  printf 'changed\n' > "$repo/tests/base.txt"
  printf 'untracked\n' > "$repo/tests/new.txt"
  run bash -c "cd '$repo' && bash '$GATE' 900-goal"
  [ "$status" -eq 1 ]
  [[ "$output" == *"tests/base.txt"* ]]
  [[ "$output" == *"tests/new.txt"* ]]

  run bash -c "cd '$repo' && bash '$GATE' --base no-such-ref 900-goal"
  [ "$status" -eq 2 ]
  [[ "$output" == *"cannot resolve base ref"* ]]
}

@test "AC-051-19 — Gate is wired into the build driver and gate lists" {
  grep -qE 'goal-contract\)' "$REPO_ROOT/scripts/run-spec-build.sh"
  grep -qF 'SPEC_GOAL_CONTRACT_CMD' "$REPO_ROOT/scripts/run-spec-build.sh"
  grep -qF 'goal-contract)' "$REPO_ROOT/scripts/run-spec-build.sh"
  grep -qE 'local gates=\(tests traceability complexity-and-principles secrets audit-trail goal-contract\)' "$REPO_ROOT/scripts/run-spec-build.sh"
  local f
  for f in "$REPO_ROOT/commands/build.md" "$BUILDER_AGENT" "$BUILDER_DOC"; do
    grep -qF 'goal-contract' "$f" || { echo "$f missing goal-contract gate id" >&2; return 1; }
    grep -qF 'scripts/check-goal-contract.sh' "$f" || { echo "$f missing gate script" >&2; return 1; }
  done
  grep -qF 'check-goal-contract.sh' "$REPO_ROOT/scripts/tests/run-spec-build.bats"
  run bash "$REPO_ROOT/scripts/tests/../check-orchestration.sh"
  [ "$status" -eq 0 ]
}

@test "AC-051-20 — Worked endpoint-p95 goal contract example" {
  local example
  example="$(awk '/^## Worked example/{f=1;next} /^## Pilot runbook/{exit} f' "$GOAL_DOC")"
  [[ "$example" == *"cuadra-erp"* ]]
  [[ "$example" == *"Baseline"* ]]
  [[ "$example" == *"p95"* ]]
  [[ "$example" == *"below 200 ms"* ]]
  [[ "$example" == *"100 concurrent users"* ]]
  [[ "$example" == *"Exact command"* ]]
  [[ "$example" == *"Verifier path:"* ]]
  [[ "$example" == *"fixture"* || "$example" == *"Fixed fixture/dataset"* ]]
  [[ "$example" == *"GOAL MET"* ]]
  [[ "$example" == *"NOT YET"* ]]
  [[ "$example" == *"Guard metrics"* ]]
  [[ "$example" == *"Max attempts: 30"* ]]
  [[ "$example" == *"5 consecutive non-improving attempts"* ]]
  [[ "$example" == *"Metric before"* ]]
  [[ "$example" == *"Metric after"* ]]
  [[ "$example" == *"Kept attempts"* ]]
  [[ "$example" == *"Discarded attempts"* ]]
}

@test "AC-051-21 — Pilot runbook defines the real-project check" {
  local runbook
  runbook="$(awk '/^## Pilot runbook/{f=1;next} f' "$GOAL_DOC" | tr '\n' ' ' | tr -s ' ')"
  [[ "$runbook" == *"cuadra-erp"* ]]
  [[ "$runbook" == *"cheap repeatable verifier"* ]]
  [[ "$runbook" == *"non-regression guard"* ]]
  [[ "$runbook" == *"00-informal.md"* ]]
  [[ "$runbook" == *"/spec"* ]]
  [[ "$runbook" == *"12-goal.md"* ]]
  [[ "$runbook" == *"/build"* ]]
  [[ "$runbook" == *"baseline measurement"* ]]
  [[ "$runbook" == *"50-attempts/"* ]]
  [[ "$runbook" == *"kept/discarded"* ]]
  [[ "$runbook" == *"final verifier output"* ]]
  [[ "$runbook" == *"30-report.md"* ]]
  [[ "$runbook" == *"human review of the diff"* ]]
}

@test "AC-051-22 — Article is recorded as a practitioner source" {
  local row
  row="$(grep -F 'https://www.webreactiva.com/blog/goal-driven-development' "$REPO_ROOT/docs/OFFICIAL_REFERENCES.md")"
  [ -n "$row" ]
  [[ "$row" == *'goal-contract.md'* ]]
  [[ "$row" == *'practitioner blog'* ]]
  [[ "$row" == *'cited from other sources'* ]]
  [[ "$row" == *'not measured here'* ]]
}

@test "AC-051-23 — Archive preserves the goal contract and attempt summary" {
  seed_archive_repo "901-goal" "yes"
  local repo="$TMPDIR_HELPER/repo"
  run bash -c "cd '$repo' && bash '$ARCHIVE' 901-goal"
  [ "$status" -eq 0 ]
  local archive="$repo/docs/changes/901-goal.md"
  [ -f "$archive" ]
  [ ! -d "$repo/specs/901-goal" ]
  grep -qF 'Baseline: 420 ms. Target: below 200 ms.' "$archive"
  grep -qF '## Goal attempts' "$archive"
  grep -qF 'baseline-sentinel' "$archive"
  grep -qF 'second-sentinel' "$archive"
  grep -qF 'Metric before: 420' "$archive"
  grep -qF 'Metric after: 380' "$archive"
  grep -qF 'Decision: kept' "$archive"
  grep -qF 'Decision: discarded' "$archive"
  grep -qF 'Files touched: src/a.js' "$archive"
  grep -qF 'Files touched: src/b.js' "$archive"
  local first_line second_line
  first_line="$(grep -n '^### 01-first-try$' "$archive" | cut -d: -f1)"
  second_line="$(grep -n '^### 02-second-try$' "$archive" | cut -d: -f1)"
  [ -n "$first_line" ] && [ -n "$second_line" ]
  [ "$first_line" -lt "$second_line" ]

  seed_archive_repo "902-plain" "no"
  run bash -c "cd '$repo' && bash '$ARCHIVE' 902-plain"
  [ "$status" -eq 0 ]
  local plain="$repo/docs/changes/902-plain.md"
  [ -f "$plain" ]
  ! grep -qF '## Goal attempts' "$plain"
  ! grep -qF '12-goal.md' "$plain"
}

@test "unit: gate usage error exits 2 and blank attempt label fails" {
  run bash "$GATE"
  [ "$status" -eq 2 ]
  local specs="$TMPDIR_HELPER/specs"
  seed_valid_goal_spec "$specs" "903-unit"
  mkdir -p "$specs/903-unit/50-attempts"
  printf 'Strategy:\nMetric before: 1\nMetric after: 2\nDecision: kept\nFiles touched: a\n' \
    > "$specs/903-unit/50-attempts/01-empty.md"
  run bash "$GATE" 903-unit "$specs"
  [ "$status" -eq 1 ]
  [[ "$output" == *"Strategy"* ]]
}


@test "unit: verifier template rejects empty, non-numeric, and unconfigured metrics" {
  local repo="$TMPDIR_HELPER/gv-metric-validation"
  setup_main_repo "$repo"
  printf 'base\n' > "$repo/file.txt"
  git -C "$repo" add -A
  git -C "$repo" commit -qm base

  run bash -c "cd '$repo' && FENCED_PATHS='never/match' GUARD_COMMANDS='true' METRIC_CMD='true' THRESHOLD='200' bash '$VERIFY_TEMPLATE'"
  [ "$status" -ne 0 ]
  [[ "$output" == *"NOT YET"* ]]
  [[ "$output" != *"GOAL MET"* ]]

  run bash -c "cd '$repo' && FENCED_PATHS='never/match' GUARD_COMMANDS='true' METRIC_CMD='echo garbage' THRESHOLD='200' bash '$VERIFY_TEMPLATE'"
  [ "$status" -ne 0 ]
  [[ "$output" == *"NOT YET"* ]]
  [[ "$output" != *"GOAL MET"* ]]

  run bash -c "cd '$repo' && env -u METRIC_CMD -u THRESHOLD FENCED_PATHS='never/match' GUARD_COMMANDS='true' bash '$VERIFY_TEMPLATE'"
  [ "$status" -ne 0 ]
  [[ "$output" == *"NOT YET"* ]]
  [[ "$output" != *"GOAL MET"* ]]
}

@test "unit: verifier template supports LOWER_IS_BETTER=1 and LOWER_IS_BETTER=0" {
  local repo="$TMPDIR_HELPER/gv-direction"
  setup_main_repo "$repo"
  printf 'base\n' > "$repo/file.txt"
  git -C "$repo" add -A
  git -C "$repo" commit -qm base

  run bash -c "cd '$repo' && FENCED_PATHS='never/match' GUARD_COMMANDS='true' METRIC_CMD='echo 150' THRESHOLD='200' LOWER_IS_BETTER='1' bash '$VERIFY_TEMPLATE'"
  [ "$status" -eq 0 ]
  [[ "$output" == *"GOAL MET"* ]]

  run bash -c "cd '$repo' && FENCED_PATHS='never/match' GUARD_COMMANDS='true' METRIC_CMD='echo 250' THRESHOLD='200' LOWER_IS_BETTER='0' bash '$VERIFY_TEMPLATE'"
  [ "$status" -eq 0 ]
  [[ "$output" == *"GOAL MET"* ]]

  run bash -c "cd '$repo' && FENCED_PATHS='never/match' GUARD_COMMANDS='true' METRIC_CMD='echo 150' THRESHOLD='200' LOWER_IS_BETTER='0' bash '$VERIFY_TEMPLATE'"
  [ "$status" -ne 0 ]
  [[ "$output" == *"NOT YET"* ]]

  run bash -c "cd '$repo' && FENCED_PATHS='never/match' GUARD_COMMANDS='true' METRIC_CMD='echo 250' THRESHOLD='200' LOWER_IS_BETTER='1' bash '$VERIFY_TEMPLATE'"
  [ "$status" -ne 0 ]
  [[ "$output" == *"NOT YET"* ]]
}

@test "unit: verifier template fails clearly when the verifier is new vs base" {
  local repo="$TMPDIR_HELPER/gv-lifecycle"
  setup_main_repo "$repo"
  printf 'base\n' > "$repo/file.txt"
  git -C "$repo" add -A
  git -C "$repo" commit -qm base
  mkdir -p "$repo/scripts"
  cp "$VERIFY_TEMPLATE" "$repo/scripts/goal-verify.sh"
  chmod +x "$repo/scripts/goal-verify.sh"
  run bash -c "cd '$repo' && bash scripts/goal-verify.sh"
  [ "$status" -ne 0 ]
  [[ "$output" == *"does not exist on base"* ]]

  git -C "$repo" add scripts/goal-verify.sh
  git -C "$repo" commit -qm "verifier on base"
  printf '\n# changed\n' >> "$repo/scripts/goal-verify.sh"
  run bash -c "cd '$repo' && bash scripts/goal-verify.sh"
  [ "$status" -ne 0 ]
  [[ "$output" == *"fenced path changed: scripts/goal-verify.sh"* ]]
}

@test "unit: verifier template detects renamed, ignored, and deleted fence changes" {
  local repo="$TMPDIR_HELPER/gv-fences"
  setup_main_repo "$repo"
  mkdir -p "$repo/tests"
  printf 'base\n' > "$repo/tests/a.txt"
  printf 'ignored/\n' > "$repo/.gitignore"
  mkdir -p "$repo/scripts"
  cp "$VERIFY_TEMPLATE" "$repo/scripts/goal-verify.sh"
  chmod +x "$repo/scripts/goal-verify.sh"
  git -C "$repo" add -A
  git -C "$repo" commit -qm base

  git -C "$repo" mv tests/a.txt src/a.txt 2>/dev/null || { mkdir -p "$repo/src"; mv "$repo/tests/a.txt" "$repo/src/a.txt"; git -C "$repo" add -A; }
  run bash -c "cd '$repo' && FENCED_PATHS='tests/' METRIC_CMD='echo 1' THRESHOLD='200' bash scripts/goal-verify.sh"
  [ "$status" -ne 0 ]
  [[ "$output" == *"tests/a.txt"* ]]

  git -C "$repo" reset -q --hard HEAD
  mkdir -p "$repo/ignored" "$repo/tests"
  printf 'secret\n' > "$repo/ignored/cache.txt"
  run bash -c "cd '$repo' && FENCED_PATHS='ignored/' METRIC_CMD='echo 1' THRESHOLD='200' bash scripts/goal-verify.sh"
  [ "$status" -ne 0 ]
  [[ "$output" == *"ignored/cache.txt"* ]]

  rm -f "$repo/ignored/cache.txt"
  git -C "$repo" rm -q tests/a.txt
  run bash -c "cd '$repo' && FENCED_PATHS='tests/' METRIC_CMD='echo 1' THRESHOLD='200' bash scripts/goal-verify.sh"
  [ "$status" -ne 0 ]
  [[ "$output" == *"tests/a.txt"* ]]
}

@test "unit: goal gate passes a valid contract with Diff block and base verifier" {
  local repo="$TMPDIR_HELPER/gate-valid"
  setup_main_repo "$repo"
  mkdir -p "$repo/scripts" "$repo/specs/904-valid/50-attempts"
  printf '#!/usr/bin/env bash\nexit 0\n' > "$repo/scripts/goal-verify.sh"
  chmod +x "$repo/scripts/goal-verify.sh"
  seed_valid_goal_spec "$repo/specs" "904-valid"
  printf 'Strategy: s\nMetric before: 10\nMetric after: 5\nDecision: kept\nFiles touched: src/a.js\n\nDiff:\n```\n+change\n```\n' \
    > "$repo/specs/904-valid/50-attempts/01-first.md"
  git -C "$repo" add -A
  git -C "$repo" commit -qm base
  run bash -c "cd '$repo' && bash '$GATE' 904-valid"
  [ "$status" -eq 0 ]
  [[ "$output" == *"PASS"* ]]
}

@test "unit: goal gate rejects missing/invalid Diff, bad filename, and labels only inside Diff" {
  local repo="$TMPDIR_HELPER/gate-attempts"
  setup_main_repo "$repo"
  mkdir -p "$repo/scripts"
  printf '#!/usr/bin/env bash\nexit 0\n' > "$repo/scripts/goal-verify.sh"
  chmod +x "$repo/scripts/goal-verify.sh"
  seed_valid_goal_spec "$repo/specs" "905-att"
  mkdir -p "$repo/specs/905-att/50-attempts"
  git -C "$repo" add -A
  git -C "$repo" commit -qm base
  local att="$repo/specs/905-att/50-attempts"

  printf 'Strategy: s\nMetric before: 10\nMetric after: 5\nDecision: kept\nFiles touched: a\n' > "$att/01-nodiff.md"
  run bash -c "cd '$repo' && bash '$GATE' 905-att"
  [ "$status" -eq 1 ]
  [[ "$output" == *"lacks a Diff: line"* ]]
  rm -f "$att/01-nodiff.md"

  printf 'Strategy: s\nMetric before: 10\nMetric after: 5\nDecision: kept\nFiles touched: a\n\nDiff:\n```\n+change\n' > "$att/01-unclosed.md"
  run bash -c "cd '$repo' && bash '$GATE' 905-att"
  [ "$status" -eq 1 ]
  [[ "$output" == *"not followed by a fenced block"* ]]
  rm -f "$att/01-unclosed.md"

  printf 'Strategy: s\nMetric before: 10\nMetric after: 5\nDecision: kept\nFiles touched: a\n\nDiff:\n```\n```\n' > "$att/01-Bad.md"
  run bash -c "cd '$repo' && bash '$GATE' 905-att"
  [ "$status" -eq 1 ]
  [[ "$output" == *"invalid filename"* ]]
  rm -f "$att/01-Bad.md"

  printf 'Strategy: s\nMetric before: 10\nMetric after: 5\nFiles touched: a\n\nDiff:\n```\n Decision: kept\n```\n' > "$att/01-context.md"
  run bash -c "cd '$repo' && bash '$GATE' 905-att"
  [ "$status" -eq 1 ]
  [[ "$output" == *"Decision"* ]]
  [[ "$output" == *"missing"* ]]
}

@test "unit: goal gate requires every attempt label and allows empty Diff block" {
  local repo="$TMPDIR_HELPER/gate-labels"
  setup_main_repo "$repo"
  mkdir -p "$repo/scripts" "$repo/specs/906-labels/50-attempts"
  printf '#!/usr/bin/env bash\nexit 0\n' > "$repo/scripts/goal-verify.sh"
  chmod +x "$repo/scripts/goal-verify.sh"
  seed_valid_goal_spec "$repo/specs" "906-labels"
  git -C "$repo" add -A
  git -C "$repo" commit -qm base
  local att="$repo/specs/906-labels/50-attempts" label content
  for label in "Strategy" "Metric before" "Metric after" "Files touched" "Decision"; do
    content="Strategy: s
Metric before: 10
Metric after: 5
Decision: kept
Files touched: a

Diff:
\`\`\`
\`\`\`
"
    printf '%s' "$content" | grep -v "^${label}:" > "$att/01-missing.md"
    run bash -c "cd '$repo' && bash '$GATE' 906-labels"
    [ "$status" -eq 1 ]
    [[ "$output" == *"$label"* ]]
    rm -f "$att/01-missing.md"
  done
  printf 'Strategy: s\nMetric before: 10\nMetric after: 5\nDecision: kept\nFiles touched: a\n\nDiff:\n```\n```\n' \
    > "$att/01-empty-diff.md"
  run bash -c "cd '$repo' && bash '$GATE' 906-labels"
  [ "$status" -eq 0 ]
}

@test "unit: goal gate validates report content and missing report" {
  local repo="$TMPDIR_HELPER/gate-report"
  setup_main_repo "$repo"
  mkdir -p "$repo/scripts"
  printf '#!/usr/bin/env bash\nexit 0\n' > "$repo/scripts/goal-verify.sh"
  chmod +x "$repo/scripts/goal-verify.sh"
  seed_valid_goal_spec "$repo/specs" "907-rep"
  git -C "$repo" add -A
  git -C "$repo" commit -qm base

  rm -f "$repo/specs/907-rep/30-report.md"
  run bash -c "cd '$repo' && bash '$GATE' 907-rep"
  [ "$status" -eq 1 ]
  [[ "$output" == *"30-report.md"* ]]

  printf '# Report\n\n## Goal\nplaceholder\n' > "$repo/specs/907-rep/30-report.md"
  run bash -c "cd '$repo' && bash '$GATE' 907-rep"
  [ "$status" -eq 1 ]
  [[ "$output" == *"baseline"* ]]
  [[ "$output" == *"final metric"* ]]
  [[ "$output" == *"attempt count"* ]]
  [[ "$output" == *"kept"* ]]
  [[ "$output" == *"discarded"* ]]

  printf '# Report\n\n## Goal\nBaseline: 10\nFinal metric: 5\nAttempts: 1\nKept attempts: 1\nDiscarded attempts: 0\n' \
    > "$repo/specs/907-rep/30-report.md"
  run bash -c "cd '$repo' && bash '$GATE' 907-rep"
  [ "$status" -eq 1 ]
  [[ "$output" == *"final verifier output"* ]]
}

@test "unit: goal gate rejects unsafe verifier paths and new/changed verifier vs base" {
  local repo="$TMPDIR_HELPER/gate-verifier"
  setup_main_repo "$repo"
  mkdir -p "$repo/scripts"
  printf '#!/usr/bin/env bash\nexit 0\n' > "$repo/scripts/goal-verify.sh"
  chmod +x "$repo/scripts/goal-verify.sh"
  seed_valid_goal_spec "$repo/specs" "908-ver"
  git -C "$repo" add -A
  git -C "$repo" commit -qm base

  sed -i 's#^Verifier path: .*#Verifier path: ../escape.sh#' "$repo/specs/908-ver/12-goal.md"
  run bash -c "cd '$repo' && bash '$GATE' 908-ver"
  [ "$status" -eq 1 ]
  [[ "$output" == *"repo-relative"* ]]
  sed -i 's#^Verifier path: .*#Verifier path: /tmp/escape.sh#' "$repo/specs/908-ver/12-goal.md"
  run bash -c "cd '$repo' && bash '$GATE' 908-ver"
  [ "$status" -eq 1 ]
  [[ "$output" == *"repo-relative"* ]]
  seed_valid_goal_spec "$repo/specs" "908-ver"

  printf '# changed\n' > "$repo/scripts/goal-verify.sh"
  run bash -c "cd '$repo' && bash '$GATE' 908-ver"
  [ "$status" -eq 1 ]
  [[ "$output" == *"fenced path changed: scripts/goal-verify.sh"* ]]
  git -C "$repo" checkout -q -- scripts/goal-verify.sh

  rm -f "$repo/scripts/goal-verify.sh"
  run bash -c "cd '$repo' && bash '$GATE' 908-ver"
  [ "$status" -eq 1 ]
  [[ "$output" == *"fenced path changed: scripts/goal-verify.sh"* ]]

  git -C "$repo" checkout -q -- scripts/goal-verify.sh
  rm -rf "$repo/specs/908-ver"
  mkdir -p "$repo/specs/908-ver"
  seed_valid_goal_spec "$repo/specs" "909-new-ver"
  python3 - "$repo/specs/909-new-ver/12-goal.md" <<'PY2'
import sys
p=sys.argv[1]
s=open(p).read().replace('scripts/goal-verify.sh', 'scripts/new-verifier.sh')
open(p,'w').write(s)
PY2
  mkdir -p "$repo/scripts"
  printf '#!/usr/bin/env bash\nexit 0\n' > "$repo/scripts/new-verifier.sh"
  chmod +x "$repo/scripts/new-verifier.sh"
  run bash -c "cd '$repo' && bash '$GATE' 909-new-ver"
  [ "$status" -eq 1 ]
  [[ "$output" == *"does not exist on base"* ]]
  [[ "$output" != *"fenced path changed: scripts/new-verifier.sh"* ]]
}

@test "unit: goal gate catches renamed, deleted, ignored, and glob fenced paths" {
  local repo="$TMPDIR_HELPER/gate-fences"
  setup_main_repo "$repo"
  mkdir -p "$repo/tests" "$repo/src" "$repo/scripts"
  printf 'base\n' > "$repo/tests/a.txt"
  printf 'ignored/\n' > "$repo/.gitignore"
  printf '#!/usr/bin/env bash\nexit 0\n' > "$repo/scripts/goal-verify.sh"
  chmod +x "$repo/scripts/goal-verify.sh"
  seed_valid_goal_spec "$repo/specs" "910-fences"
  git -C "$repo" add -A
  git -C "$repo" commit -qm base

  git -C "$repo" mv tests/a.txt src/a.txt
  run bash -c "cd '$repo' && bash '$GATE' 910-fences"
  [ "$status" -eq 1 ]
  [[ "$output" == *"tests/a.txt"* ]]
  git -C "$repo" reset -q --hard HEAD

  mkdir -p "$repo/ignored"
  printf 'x\n' > "$repo/ignored/cache.txt"
  run bash -c "cd '$repo' && bash '$GATE' 910-fences"
  [ "$status" -eq 0 ]
  sed -i '/^tests\/$/a ignored/' "$repo/specs/910-fences/12-goal.md"
  sed -i '/^tests\/$/a tests/*.js' "$repo/specs/910-fences/12-goal.md"
  run bash -c "cd '$repo' && bash '$GATE' 910-fences"
  [ "$status" -eq 1 ]
  [[ "$output" == *"ignored/cache.txt"* ]]
  rm -f "$repo/ignored/cache.txt"

  mkdir -p "$repo/tests/sub"
  printf 'x\n' > "$repo/tests/sub/deep.js"
  run bash -c "cd '$repo' && bash '$GATE' 910-fences"
  [ "$status" -eq 1 ]
  [[ "$output" == *"tests/sub/deep.js"* ]]
  rm -rf "$repo/tests/sub"

  git -C "$repo" rm -q tests/a.txt
  run bash -c "cd '$repo' && bash '$GATE' 910-fences"
  [ "$status" -eq 1 ]
  [[ "$output" == *"tests/a.txt"* ]]
}

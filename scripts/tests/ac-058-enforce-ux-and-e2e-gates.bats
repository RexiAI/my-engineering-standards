#!/usr/bin/env bats
# Acceptance tests for spec 058-enforce-ux-and-e2e-gates (AC-058-01..AC-058-10).

setup() {
  REPO_ROOT="$(cd "$BATS_TEST_DIRNAME/../.." && pwd)"
  TMP_DIR="$(mktemp -d)"
}

teardown() {
  rm -rf "$TMP_DIR"
}

make_frontend_spec() {
  local dir="$1" slug="$2"
  mkdir -p "$dir/specs/$slug/20-acceptance"
  printf '{"rewrites":[]}\n' > "$dir/vercel.json"
  printf '# Tasks\n\n## Task 1\nDo UI work.\n' > "$dir/specs/$slug/10-tasks.md"
  printf '## AC-001-01 — sample\nGiven x\nWhen y\nThen z\n' > "$dir/specs/$slug/20-acceptance/AC-001-01.md"
  printf '# Report\nAll green.\n' > "$dir/specs/$slug/30-report.md"
  cat > "$dir/specs/$slug/25-verification.md" <<'EOF'
# Verification
Verdict: PASS

## Evidence: scenario traceability
command: scripts/check-scenario-traceability.sh
exit: 0
at: 2026-12-26T10:00:00Z
ok

## Evidence: full test suite
command: npm test
exit: 0
at: 2026-12-26T10:00:01Z
ok

## Evidence: complexity gate
command: npm run lint
exit: 0
at: 2026-12-26T10:00:02Z
ok

## Evidence: design-principles gate
command: scripts/check-code-principles.sh
exit: 0
at: 2026-12-26T10:00:03Z
ok

## Evidence: scenario-to-behavior spot check
command: npm test
exit: 0
at: 2026-12-26T10:00:04Z
ok
EOF
}

@test "AC-058-01: frontend spec without 15-design.md and without Design: skipped fails" {
  make_frontend_spec "$TMP_DIR" "001-ui"
  run "$REPO_ROOT/scripts/check-audit-trail.sh" "001-ui" "$TMP_DIR/specs"
  [ "$status" -ne 0 ]
  [[ "$output" == *"missing 15-design.md"* ]]
}

@test "AC-058-02: frontend spec with explicit Design: skipped in 10-tasks.md passes" {
  make_frontend_spec "$TMP_DIR" "001-ui"
  printf 'Design: skipped (no UI surface)\n' >> "$TMP_DIR/specs/001-ui/10-tasks.md"
  run "$REPO_ROOT/scripts/check-audit-trail.sh" "001-ui" "$TMP_DIR/specs"
  [ "$status" -eq 0 ]
  [[ "$output" == *"explicitly skipped"* ]]
}

@test "AC-058-03: present 15-design.md without ## Design Laws fails and with it passes" {
  make_frontend_spec "$TMP_DIR" "001-ui"
  printf '# Design Spec\n\n## Design Read\nNice.\n' > "$TMP_DIR/specs/001-ui/15-design.md"
  run "$REPO_ROOT/scripts/check-audit-trail.sh" "001-ui" "$TMP_DIR/specs"
  [ "$status" -ne 0 ]
  [[ "$output" == *"Design Laws"* ]]

  printf '\n## Design Laws\n| Task | Law | Applies to | Consequence | Check |\n' >> "$TMP_DIR/specs/001-ui/15-design.md"
  run "$REPO_ROOT/scripts/check-audit-trail.sh" "001-ui" "$TMP_DIR/specs"
  [ "$status" -eq 0 ]
}

@test "AC-058-04: check-ux-laws.sh fails on min-height: 0 inside @media (min-width) without pointer: fine" {
  mkdir -p "$TMP_DIR/src"
  printf '@media (min-width: 768px) {\n  .site-footer a { min-height: 0; }\n}\n' > "$TMP_DIR/src/footer.css"
  run "$REPO_ROOT/scripts/check-ux-laws.sh" "$TMP_DIR"
  [ "$status" -ne 0 ]
  [[ "$output" == *"Fitts's Law"* ]]
}

@test "AC-058-05: check-ux-laws.sh passes when min-height: 0 is guarded by pointer: fine" {
  mkdir -p "$TMP_DIR/src"
  printf '@media (hover: hover) and (pointer: fine) and (min-width: 768px) {\n  .site-footer a { min-height: 0; }\n}\n' > "$TMP_DIR/src/footer.css"
  run "$REPO_ROOT/scripts/check-ux-laws.sh" "$TMP_DIR"
  [ "$status" -eq 0 ]
}

@test "AC-058-06: check-ux-laws.sh warns on footer without nav and form with >5 controls and exits 0" {
  mkdir -p "$TMP_DIR/src"
  printf 'export function F(){ return <footer><ul><li><a href="/p">P</a></li></ul></footer> }\n' > "$TMP_DIR/src/F.tsx"
  printf 'export function G(){ return <form><input /><input /><input /><input /><input /><input /><select /></form> }\n' > "$TMP_DIR/src/G.tsx"
  run "$REPO_ROOT/scripts/check-ux-laws.sh" "$TMP_DIR"
  [ "$status" -eq 0 ]
  [[ "$output" == *"Jakob's Law"* ]]
  [[ "$output" == *"Hick/Miller's Law"* ]]
}

@test "AC-058-07: run-spec-build.sh wires ux-laws local gate and respects SPEC_UX_LAWS_CMD" {
  grep -q 'ux-laws)' "$REPO_ROOT/scripts/run-spec-build.sh"
  grep -q 'SPEC_UX_LAWS_CMD' "$REPO_ROOT/scripts/run-spec-build.sh"
  run "$REPO_ROOT/scripts/check-ux-laws.sh" --selftest
  [ "$status" -eq 0 ]
}

@test "AC-058-08: builder.md instructs reading 15-design.md and verifying Design Laws" {
  grep -q '15-design.md' "$REPO_ROOT/docs/spec-pipeline/builder.md"
  grep -q 'Design Laws' "$REPO_ROOT/docs/spec-pipeline/builder.md"
}

@test "AC-058-09: AGENTS.md documents check-ux-laws.sh and mandates test:e2e + UX core set on UI PRs" {
  grep -q 'scripts/check-ux-laws.sh' "$REPO_ROOT/AGENTS.md"
  grep -q 'test:e2e' "$REPO_ROOT/AGENTS.md"
  grep -q 'skills/design-read/references/ux.md' "$REPO_ROOT/AGENTS.md"
}

@test "AC-058-10: design-read skill requires executable E2E assertions for Fitts's Law" {
  grep -q 'executable E2E test' "$REPO_ROOT/skills/design-read/SKILL.md"
  grep -q 'Playwright/E2E assertion' "$REPO_ROOT/skills/design-read/references/ux.md"
}

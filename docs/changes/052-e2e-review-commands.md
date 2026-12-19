# 052-e2e-review-commands

> Spec pipeline archive. Original source: `specs/052-e2e-review-commands/` (deleted by this script).
> Archived: 2026-12-19

## Original ask

# 052 — Add `/e2e` and `/review` Slash Commands

## Problem

Users cannot invoke the `e2e-runner` and `pr-review` agents directly as top-level
slash commands in interactive sessions (Antigravity and OpenCode). Both agents must
remain subagents (`subagent: true`, `mainAgent: false`) so they preserve their
restricted toolsets, permission boundaries, and isolated contexts without replacing
the primary session agent.

## Desired Behavior

Add two thin slash commands — `/e2e` and `/review` — across both harnesses:

1. **OpenCode commands**:
   - `commands/e2e.md` — thin command that delegates `$ARGUMENTS` to the `e2e-runner`
     subagent (supporting both authoring/maintaining E2E suites and bounded bug-bash
     runs).
   - `commands/review.md` — thin command that delegates `$ARGUMENTS` (PR number,
     branch/commit range, or current local diff when omitted) to the `pr-review`
     agent for read-only review and concrete suggested fixes only.

2. **Antigravity slash-command skills**:
   - `.agents/skills/e2e/SKILL.md` — thin `/e2e` skill that delegates to `e2e-runner`
     via `invoke_subagent`, preserving `e2e-runner`'s scope (`tests/**` and
     `e2e.config.ts` edits only, ground-truth from run artifacts, no commit/push).
   - `.agents/skills/review/SKILL.md` — thin `/review` skill that delegates to
     `pr-review` via `invoke_subagent`, preserving `pr-review`'s read-only scope lock
     (review and suggest fixes only — never edits, commits, approves, merges, or pushes).

3. **Constraints & non-goals**:
   - Do **not** change `agents/e2e-runner.md` or `agents/pr-review.md` to
     `mainAgent: true` or widen their permissions/tools.
   - Keep both commands thin pointers to their respective agents — do not duplicate
     agent operating contracts or framework rules into the command/skill files.
   - Update `docs/ANTIGRAVITY.md` (and `scripts/check-antigravity.sh` / tests as needed)
     so `/e2e` and `/review` are documented and mechanically validated alongside
     `/spec`, `/build`, and `/autopilot`.
   - No UI surface (backend/standards-repo markdown, shell checks, and BATS tests only).

## Tasks

# 052 — Add `/e2e` and `/review` Slash Commands

Design: skipped (no UI surface)

## Tasks

### Task 1 — Add OpenCode `/e2e` and `/review` commands (`commands/e2e.md`, `commands/review.md`)

Acceptance criteria:
- `commands/e2e.md` exists with valid YAML frontmatter containing a non-empty `description`.
- `commands/e2e.md` delegates `$ARGUMENTS` to the `` `e2e-runner` subagent `` (matching `scripts/check-orchestration.sh`'s agent-reference pattern) and states support for both `e2e-runner` duties (authoring/maintaining E2E journeys and bounded bug-bash runs).
- `commands/e2e.md` stays a thin pointer (≤ 40 lines) without duplicating `agents/e2e-runner.md` operating steps or `skills/e2e-testing/SKILL.md` framework rules, and never instructs committing, pushing, or editing outside `tests/**` and `e2e.config.ts`.
- `commands/review.md` exists with valid YAML frontmatter containing a non-empty `description`.
- `commands/review.md` delegates `$ARGUMENTS` — supporting a PR number, a branch/commit range, or the current local diff when `$ARGUMENTS` is omitted — to the `` `pr-review` subagent `` (matching `scripts/check-orchestration.sh`'s agent-reference pattern).
- `commands/review.md` instructs the caller to gather the diff read-only and pass it inline to `pr-review` without modifying the working tree, preserving `pr-review`'s read-only scope lock (review and concrete suggested fixes only — never edits, commits, approves, merges, or pushes).
- `commands/review.md` stays a thin pointer (≤ 40 lines) without duplicating `agents/pr-review.md` rules.
- `scripts/check-orchestration.sh` exits `0` with both commands present.

Scenarios: `20-acceptance/AC-052-opencode-commands.md` (`AC-052-01`, `AC-052-02`, `AC-052-03`).

### Task 2 — Add Antigravity `/e2e` and `/review` slash-command skills (`.agents/skills/e2e/SKILL.md`, `.agents/skills/review/SKILL.md`)

Acceptance criteria:
- `.agents/skills/e2e/SKILL.md` exists with valid Agent Skills YAML frontmatter: `name: e2e`, non-empty `description` (1–1024 chars), and `license: See repo root`.
- `.agents/skills/e2e/SKILL.md` delegates to `e2e-runner` via `invoke_subagent` (`TypeName: "e2e-runner"`), supports both E2E journey authoring/maintenance and bounded bug-bash runs, preserves `e2e-runner`'s scope (`tests/**` and `e2e.config.ts` edits only, ground-truth from run artifacts, no commit/push), and stays thin (≤ 80 lines, no duplicated agent/framework rules).
- `.agents/skills/review/SKILL.md` exists with valid Agent Skills YAML frontmatter: `name: review`, non-empty `description` (1–1024 chars), and `license: See repo root`.
- `.agents/skills/review/SKILL.md` gathers the requested diff read-only (PR number, branch/commit range, or current local diff when omitted) without mutating the working tree, delegates to `pr-review` via `invoke_subagent` (`TypeName: "pr-review"`), preserves `pr-review`'s read-only scope lock (review and concrete suggested fixes only — never edits, commits, approves, merges, or pushes), and stays thin (≤ 80 lines, no duplicated agent rules).
- `agents/e2e-runner.md` and `agents/pr-review.md` are untouched: both retain `subagent: true`, `mainAgent: false`, and their existing `tools` / `permission` boundaries.

Scenarios: `20-acceptance/AC-052-antigravity-skills.md` (`AC-052-04`, `AC-052-05`, `AC-052-06`).

### Task 3 — Document and mechanically validate `/e2e` and `/review` (`docs/ANTIGRAVITY.md`, `scripts/check-antigravity.sh`, and tests)

Acceptance criteria:
- `docs/ANTIGRAVITY.md` updates the Architecture Mapping table and slash-command documentation to include `/e2e` (`.agents/skills/e2e/SKILL.md` → `e2e-runner`) and `/review` (`.agents/skills/review/SKILL.md` → `pr-review`) alongside `/spec`, `/build`, and `/autopilot`, noting that both agents remain `subagent: true`, `mainAgent: false`.
- `scripts/check-antigravity.sh` extends `required_skills` to `("spec", "build", "autopilot", "e2e", "review")`, validates existence, frontmatter, `name` match, `description` length (1–1024), and ≤ 500-line cap for all five slash-command skills, and fails closed (exit `1`) when `e2e` or `review` is missing or malformed.
- `scripts/check-antigravity.sh` and `scripts/check-antigravity.sh --self-test` exit `0`.
- BATS tests under `scripts/tests/` trace every scenario ID `AC-052-01` through `AC-052-09` so `scripts/check-scenario-traceability.sh --spec 052-e2e-review-commands` exits `0`.

Scenarios: `20-acceptance/AC-052-docs-and-validation.md` (`AC-052-07`, `AC-052-08`, `AC-052-09`).

## Open Questions

None (autopilot decision recorded in `specs/052-e2e-review-commands/45-decisions.md`).

## Acceptance scenarios

## AC-052-01 — OpenCode `/e2e` command delegates `$ARGUMENTS` to `e2e-runner`
## AC-052-02 — OpenCode `/review` command delegates diff review to `pr-review` read-only
## AC-052-03 — Orchestration check validates `/e2e` and `/review` OpenCode commands
## AC-052-04 — Antigravity `/e2e` skill delegates to `e2e-runner` via `invoke_subagent`
## AC-052-05 — Antigravity `/review` skill delegates to `pr-review` via `invoke_subagent` read-only
## AC-052-06 — `e2e-runner` and `pr-review` remain restricted subagents
## AC-052-07 — `scripts/check-antigravity.sh` validates `/e2e` and `/review` skills
## AC-052-08 — `scripts/check-antigravity.sh` fails closed on missing or invalid `/e2e` or `/review` skill
## AC-052-09 — `docs/ANTIGRAVITY.md` documents `/e2e` and `/review` slash commands

## Verification

# Verification — 052-e2e-review-commands

Verdict: PASS

## Finding: no unaccounted behavior
Diff reviewed across `commands/e2e.md`, `commands/review.md`, `.agents/skills/e2e/SKILL.md`, `.agents/skills/review/SKILL.md`, `docs/ANTIGRAVITY.md`, `scripts/check-antigravity.sh`, and `scripts/tests/ac-052-e2e-review-commands.bats`. Every change traces directly to Tasks 1–3 of `10-tasks.md`; `agents/e2e-runner.md` and `agents/pr-review.md` are untouched. No unaccounted behavior found.

## Evidence: scenario traceability

command: bash scripts/check-scenario-traceability.sh --spec 052-e2e-review-commands
exit: 0
at: 2026-12-19T16:07:21Z

Scenario IDs found: 9 live, 758 archived

PASS AC-052-01 — traced to a test
PASS AC-052-02 — traced to a test
PASS AC-052-03 — traced to a test
PASS AC-052-04 — traced to a test
PASS AC-052-05 — traced to a test
PASS AC-052-06 — traced to a test
PASS AC-052-07 — traced to a test
PASS AC-052-08 — traced to a test
PASS AC-052-09 — traced to a test

✔ Scenario traceability check: every scenario traced, every reference resolves.

## Evidence: full test suite

command: bats scripts/tests/ac-052-e2e-review-commands.bats scripts/tests/antigravity.bats scripts/tests/check-orchestration.bats scripts/tests/check-skills.bats
exit: 0
at: 2026-12-19T16:08:07Z

ac-052-e2e-review-commands.bats (9/9 passed)
antigravity.bats (6/6 passed)
check-orchestration.bats (3/3 passed)
check-skills.bats (8/8 passed)

26 tests, 0 failures

## Evidence: complexity gate

command: bash scripts/check-code-principles.sh
exit: 0
at: 2026-12-19T16:07:33Z

Checking design principles in: . (tier: mvp)
PASS Complexity/KISS (java): no violations found
PASS Complexity/KISS (python): no violations found
✔ Design-principles check: 0 FAIL(s), 74 WARN(s).

## Evidence: design-principles gate

command: bash scripts/check-code-principles.sh
exit: 0
at: 2026-12-19T16:07:33Z

Checking design principles in: . (tier: mvp)
PASS Complexity/KISS (java): no violations found
WARN Method body >20 lines (go): ./ci/templates/go-saga-lint.go:45:71:main:KISS_LINES=28
WARN Method body >20 lines (go): ./ci/templates/go-saga-lint.go:101:124:checkCompensationPairs:KISS_LINES=25
WARN Method body >20 lines (node): ./skills/hallmark/site/examples/cobalt-01/script.js:111:242::KISS_LINES=38
PASS Complexity/KISS (python): no violations found
PASS SOLID-SRP / SOLID-OCP / SOLID-LSP / SOLID-ISP / SOLID-DIP: no violations
PASS Component-per-file: no violations
Property tests: skipped (project tier is mvp — production+ required)
✔ Design-principles check: 0 FAIL(s), 74 WARN(s).
  WARNs are review hints — verify each before merging.

## Evidence: scenario-to-behavior spot check

command: bats -f "AC-052-0[1478]" scripts/tests/ac-052-e2e-review-commands.bats
exit: 0
at: 2026-12-19T16:08:21Z

ac-052-e2e-review-commands.bats
   1/4 ✓ AC-052-01: OpenCode /e2e command delegates $ARGUMENTS to e2e-runner
   2/4 ✓ AC-052-04: Antigravity /e2e skill delegates to e2e-runner via invoke_subagent
   3/4 ✓ AC-052-07: scripts/check-antigravity.sh validates all 5 slash-command skills
   4/4 ✓ AC-052-08: scripts/check-antigravity.sh fails closed on missing or invalid /e2e or /review skill

4 tests, 0 failures

## Quality gates

# Build Report — 052-e2e-review-commands


## Summary

Implemented `/e2e` and `/review` slash commands across both OpenCode (`commands/e2e.md`, `commands/review.md`) and Antigravity (`.agents/skills/e2e/SKILL.md`, `.agents/skills/review/SKILL.md`), documented them in `docs/ANTIGRAVITY.md`, extended `scripts/check-antigravity.sh` to enforce all 5 slash-command skills, and added BATS acceptance tests (`scripts/tests/ac-052-e2e-review-commands.bats`) tracing `AC-052-01` through `AC-052-09`.

## Complexity & Shape Summary

- `commands/e2e.md`: 14 lines (cap: 40)
- `commands/review.md`: 15 lines (cap: 40)
- `.agents/skills/e2e/SKILL.md`: 33 lines (cap: 80)
- `.agents/skills/review/SKILL.md`: 35 lines (cap: 80)
- `scripts/check-antigravity.sh`: 3-line extension of `required_skills` tuple and status message (no new branches, cyclomatic complexity unchanged).
- `scripts/tests/ac-052-e2e-review-commands.bats`: thin helpers (`parse_yaml_frontmatter`, `make_antigravity_fixture`), cyclomatic complexity ≤ 2 per helper.
- `agents/e2e-runner.md` and `agents/pr-review.md`: untouched (`subagent: true`, `mainAgent: false`, permissions intact).
- Project tier: `mvp` (property tests skipped per tier table).

## Gate Results

### `traceability` (`scripts/check-scenario-traceability.sh`)
- command: `bash scripts/check-scenario-traceability.sh --spec 052-e2e-review-commands`
- exit: 0
- at: 2026-12-19T16:07:21Z
- result: PASS (9/9 live scenarios `AC-052-01`..`AC-052-09` traced)

### `complexity-and-principles` (`scripts/check-code-principles.sh`)
- command: `bash scripts/check-code-principles.sh`
- exit: 0
- at: 2026-12-19T16:07:33Z
- result: PASS (0 FAILs, 74 pre-existing WARNs outside spec 052 surface)

### `secrets` (`scripts/check-no-hardcoded-secrets.sh`)
- command: `bash scripts/check-no-hardcoded-secrets.sh`
- exit: 0
- at: 2026-12-19T16:07:34Z
- result: PASS (no hardcoded credential values)

### `audit-trail` (`scripts/check-audit-trail.sh`)
- command: `bash scripts/check-audit-trail.sh 052-e2e-review-commands`
- exit: 0
- at: 2026-12-19T16:08:50Z
- result: PASS (folder complete, autopilot decisions present, all 5 evidence blocks verified)

### Additional Repository Gates
- `bash scripts/check-orchestration.sh`: exit 0 at `2026-12-19T16:07:23Z` — PASS (all orchestration references valid)
- `bash scripts/check-antigravity.sh` & `--self-test`: exit 0 at `2026-12-19T16:07:23Z` — PASS (all 5 slash-command skills + 7 self-test cases)
- `bash scripts/check-skills.sh`: exit 0 at `2026-12-19T16:07:25Z` — PASS (1 pre-existing warning in `skills/hallmark/SKILL.md`)
- `bash scripts/check-agent-loading.sh`: exit 0 at `2026-12-19T16:07:26Z` — PASS
- `bash scripts/check-doc-section-refs.sh && bash scripts/check-agent-line-cap.sh`: exit 0 at `2026-12-19T16:07:38Z` — PASS
- `bash scripts/check-bats-assertions.sh scripts/tests`: exit 0 — PASS (127 bats files, no vacuous assertions)

## Final Test Status

- command: `bats scripts/tests/ac-052-e2e-review-commands.bats scripts/tests/antigravity.bats scripts/tests/check-orchestration.bats scripts/tests/check-skills.bats`
- exit: 0
- at: 2026-12-19T16:08:07Z
- status: PASS (26 tests, 0 failures)

## Remediation Record

none

## Final Audit Resolution (`32-final-audit.md`)

- **Incomplete** (Tasks 1–3): All 3 tasks implemented and verified green.
- **Assumed without checking**: All listed gates executed directly and observed exit 0.
- **Not exercised**: All 9 acceptance scenarios (`AC-052-01`..`AC-052-09`), `check-antigravity.sh --self-test`, and related BATS suites executed and passed.

## Mutation testing

command: /home/dbueno/projects/my-engineering-standards-spec-052/scripts/run-mutation.sh --tier mvp --risk standard --evidence specs/052-e2e-review-commands/30-report.md
exit: 0
at: 2026-12-19T16:46:31Z
score_covered: n/a
score_including_no_coverage: n/a
threshold: 80
verdict: SKIP
reason: skipped (tier: mvp)

Autopilot: true
Autopilot decisions: 1

## 32-final-audit.md

# Final Audit — 052-e2e-review-commands

## Incomplete
- Task 1 (`commands/e2e.md`, `commands/review.md`) not yet implemented.
- Task 2 (`.agents/skills/e2e/SKILL.md`, `.agents/skills/review/SKILL.md`) not yet implemented.
- Task 3 (`docs/ANTIGRAVITY.md`, `scripts/check-antigravity.sh`, and `scripts/tests/ac-052-e2e-review-commands.bats`) not yet implemented.

## Assumed without checking
- None yet; will verify `scripts/check-orchestration.sh`, `scripts/check-antigravity.sh`, `scripts/check-antigravity.sh --self-test`, `scripts/check-skills.sh`, `scripts/check-agent-loading.sh`, `scripts/check-code-principles.sh`, `scripts/check-no-hardcoded-secrets.sh`, `scripts/check-scenario-traceability.sh`, and `scripts/check-audit-trail.sh` directly after implementation.

## Not exercised
- Acceptance tests `AC-052-01` through `AC-052-09` have not yet been written or executed.
- Live `scripts/check-antigravity.sh --self-test` and full BATS suite have not yet been executed in this worktree.

## 40-deploy.md

# Deploy evidence

Deploy URL: none
Build status: skip
Health check: skip
E2E: skip
Verdict: SKIPPED
Reason: Non-frontend repo — deploy verification not applicable
Checked at: 2026-12-19T16:51:42Z

## 45-decisions.md

Condition: Acceptance criteria ambiguous — how /review passes a PR, branch/commit range, or local diff to read-only pr-review (which denies bash and edit)
Options: pass gathered diff inline in the subagent prompt (working tree untouched) | write temporary .pr-review/ files in the workspace | grant bash tool to pr-review
Chosen: pass gathered diff inline in the subagent prompt (working tree untouched)
Why: Most conservative reversible option: preserves pr-review's read-only permission boundary and avoids dirtying the working tree with temporary files
Reversibility: High — confined to prose in commands/review.md and .agents/skills/review/SKILL.md
At: 2026-12-19T16:04:13Z


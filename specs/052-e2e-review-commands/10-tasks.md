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

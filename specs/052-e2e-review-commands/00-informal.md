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

# AC-052: Antigravity `/e2e` and `/review` slash-command skills

## AC-052-04 — Antigravity `/e2e` skill delegates to `e2e-runner` via `invoke_subagent`
Given the repository contains `.agents/skills/e2e/SKILL.md`
When its frontmatter and body are inspected
Then its YAML frontmatter declares `name: e2e` and a non-empty `description` (at most 1024 chars)
And it delegates to `e2e-runner` via `invoke_subagent` for both authoring/maintaining E2E suites and bounded bug-bash runs
And it preserves `e2e-runner`'s scope (`tests/**` and `e2e.config.ts` edits only, ground truth from run artifacts, no commit/push)
And it stays thin (at most 80 lines)

## AC-052-05 — Antigravity `/review` skill delegates to `pr-review` via `invoke_subagent` read-only
Given the repository contains `.agents/skills/review/SKILL.md`
When its frontmatter and body are inspected
Then its YAML frontmatter declares `name: review` and a non-empty `description` (at most 1024 chars)
And it gathers the requested diff read-only (PR number, branch/commit range, or current local diff when omitted) without mutating the working tree
And it delegates to `pr-review` via `invoke_subagent`
And it preserves `pr-review`'s read-only scope lock (review and concrete suggested fixes only — never edits, commits, approves, merges, or pushes)
And it stays thin (at most 80 lines)

## AC-052-06 — `e2e-runner` and `pr-review` remain restricted subagents
Given `agents/e2e-runner.md` and `agents/pr-review.md`
When their YAML frontmatter is parsed
Then both declare `subagent: true` and `mainAgent: false`
And `agents/e2e-runner.md` restricts `edit` permissions to `tests/**` and `e2e.config.ts` and denies `git commit*` and `git push*`
And `agents/pr-review.md` denies all `edit` and `bash` permissions and omits `tools`

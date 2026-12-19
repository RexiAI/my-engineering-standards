# AC-052: OpenCode `/e2e` and `/review` commands

## AC-052-01 — OpenCode `/e2e` command delegates `$ARGUMENTS` to `e2e-runner`
Given the repository contains `commands/e2e.md`
When its frontmatter and body are inspected
Then it has valid YAML frontmatter with a non-empty `description`
And it references `$ARGUMENTS` and delegates to the `` `e2e-runner` subagent ``
And it mentions both authoring/maintaining E2E suites and bounded bug-bash runs
And it stays thin (at most 40 lines) without instructing commits or pushes

## AC-052-02 — OpenCode `/review` command delegates diff review to `pr-review` read-only
Given the repository contains `commands/review.md`
When its frontmatter and body are inspected
Then it has valid YAML frontmatter with a non-empty `description`
And it references `$ARGUMENTS` for a PR number, branch/commit range, or current local diff when omitted
And it delegates to the `` `pr-review` subagent `` passing the gathered diff inline without modifying the working tree
And it states the read-only scope lock (review and concrete suggested fixes only — no edits, commits, approvals, merges, or pushes)
And it stays thin (at most 40 lines)

## AC-052-03 — Orchestration check validates `/e2e` and `/review` OpenCode commands
Given `commands/e2e.md` and `commands/review.md` exist alongside `agents/e2e-runner.md` and `agents/pr-review.md`
When `scripts/check-orchestration.sh` is run against the repository
Then it exits with status `0` and reports zero broken references

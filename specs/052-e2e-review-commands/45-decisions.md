Condition: Acceptance criteria ambiguous — how /review passes a PR, branch/commit range, or local diff to read-only pr-review (which denies bash and edit)
Options: pass gathered diff inline in the subagent prompt (working tree untouched) | write temporary .pr-review/ files in the workspace | grant bash tool to pr-review
Chosen: pass gathered diff inline in the subagent prompt (working tree untouched)
Why: Most conservative reversible option: preserves pr-review's read-only permission boundary and avoids dirtying the working tree with temporary files
Reversibility: High — confined to prose in commands/review.md and .agents/skills/review/SKILL.md
At: 2026-12-19T16:04:13Z


# AC-052: Documentation and mechanical validation for `/e2e` and `/review`

## AC-052-07 — `scripts/check-antigravity.sh` validates `/e2e` and `/review` skills
Given `.agents/skills/{spec,build,autopilot,e2e,review}/SKILL.md` exist with valid frontmatter
When `scripts/check-antigravity.sh` and `scripts/check-antigravity.sh --self-test` are run
Then both exit with status `0`
And `scripts/check-antigravity.sh` reports all 5 slash-command skills passing Agent Skills checks

## AC-052-08 — `scripts/check-antigravity.sh` fails closed on missing or invalid `/e2e` or `/review` skill
Given an isolated copy of the repository fixture where `.agents/skills/e2e/SKILL.md` or `.agents/skills/review/SKILL.md` is removed or has a mismatched `name` field
When `scripts/check-antigravity.sh` is run against that fixture
Then it exits with status `1`
And stdout reports a `FAIL:` violation naming the missing or invalid skill

## AC-052-09 — `docs/ANTIGRAVITY.md` documents `/e2e` and `/review` slash commands
Given the repository contains `docs/ANTIGRAVITY.md`
When its Architecture Mapping and slash-command sections are inspected
Then it lists `/e2e` (`.agents/skills/e2e/SKILL.md`) delegating to `e2e-runner`
And it lists `/review` (`.agents/skills/review/SKILL.md`) delegating to `pr-review`
And it notes that both agents remain `subagent: true`, `mainAgent: false`

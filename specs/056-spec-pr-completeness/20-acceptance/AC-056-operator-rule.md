# AC-056 (Task 4): Operator rule documented

## AC-056-12 — AGENTS.md carries the rule
Given AGENTS.md §General Rules
When grepped
Then it contains `docs/changes/<slug>.md` and `gh pr checks <n> --watch` and forbids reporting from a partial check list

## AC-056-13 — pr-opener.md carries the rule
Given docs/spec-pipeline/pr-opener.md
When grepped
Then it contains `docs/changes/<slug>.md` and `gh pr checks <n> --watch` and forbids reporting from a partial check list

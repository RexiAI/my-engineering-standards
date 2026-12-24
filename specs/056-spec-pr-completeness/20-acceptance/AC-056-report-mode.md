# AC-056 (Task 2): Archive check report mode

## AC-056-07 — Report mode warns and passes
Given a tracked finished spec `<slug>` with no docs/changes/<slug>.md
When `check-specs-archived.sh --report` runs
Then exit is 0
And output contains `::warning::`, `<slug>` and `scripts/run-spec-build.sh --resume <slug>`

## AC-056-08 — Default mode still fails
Given the same tree as AC-056-07
When `check-specs-archived.sh` runs with no flag
Then exit is 1

## AC-056-09 — Workflow wiring
Given `.github/workflows/self-ci.yml`
When it is read
Then a step runs `check-specs-archived.sh --report` only when the PR is a draft
And the strict step keeps its non-draft-PR / push-to-main condition

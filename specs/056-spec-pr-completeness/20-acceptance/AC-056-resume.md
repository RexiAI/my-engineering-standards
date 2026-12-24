# AC-056 (Task 1): Resume missing stages 5c/5d

## AC-056-01 — Both stages missing
Given a green 30-report.md, no 40-deploy.md and no docs/changes/<slug>.md
And SPEC_DEPLOY_CMD and SPEC_PR_CMD are recording stubs
When `run-spec-build.sh --resume <slug>` runs
Then the deploy stub is called once, then the PR stub with `--stage 5d <slug>`
And no other stage is invoked and exit is 0

## AC-056-02 — Only 5d missing
Given a green 30-report.md and an existing 40-deploy.md without `Verdict: ESCALATED`
And no docs/changes/<slug>.md
When resume runs
Then the deploy stub is not called and the PR stub is called with `--stage 5d <slug>`

## AC-056-03 — Both done
Given a green 30-report.md, 40-deploy.md and docs/changes/<slug>.md
When resume runs
Then neither stub is called, output contains `already complete`, exit is 0

## AC-056-04 — 30-report.md missing
Given no specs/<slug>/30-report.md
When resume runs
Then exit is 1 and neither stub is called

## AC-056-05 — 30-report.md not green
Given a 30-report.md containing a `FAIL` verdict
When resume runs
Then exit is 1 and neither stub is called

## AC-056-06 — Escalated deploy is not archived
Given a green 30-report.md and a 40-deploy.md with line-start `Verdict: ESCALATED`
When resume runs
Then exit is 1 and the PR stub is not called

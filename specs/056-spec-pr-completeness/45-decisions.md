Condition: Acceptance criteria ambiguous: CLI shape of check-specs-archived.sh report mode not named
Options: --report flag; env var; separate script
Chosen: Add a --report flag; no-arg default stays strict
Why: Smallest reversible change; default behavior unchanged for ready PRs and main
Reversibility: Reversible: flag can be renamed in a follow-up PR
At: 2026-12-24T19:09:11Z

Condition: Acceptance criteria ambiguous: definition of a green 30-report.md for --resume
Options: Reuse open-spec-pr.sh precondition; new definition
Chosen: Same rule open-spec-pr.sh enforces: file exists, non-empty, no FAIL/BLOCK verdict, has ## Mutation testing block without FAIL/BLOCK
Why: Most conservative; one definition of green across the pipeline
Reversibility: Reversible via PR review
At: 2026-12-24T19:09:11Z

Condition: Acceptance criteria ambiguous: whether --resume must itself verify an open PR exists
Options: Query gh in resume; leave to open-spec-pr.sh
Chosen: Resume does not query gh; it only checks local artifacts; stage 5d push precondition stays in open-spec-pr.sh
Why: Informal acceptance tests stub only SPEC_DEPLOY_CMD/SPEC_PR_CMD; avoids new network dependency
Reversibility: Reversible: a gh check can be added later
At: 2026-12-24T19:09:11Z

Condition: Acceptance criteria ambiguous: resume when 40-deploy.md records Verdict: ESCALATED (phase-3 exhaustion)
Options: Run 5d anyway; skip 5d and stop; refuse
Chosen: Refuse with exit 1 and do not run 5d
Why: Most conservative: spec 031 hands escalated deploys to the human; resume must not archive them
Reversibility: Reversible via follow-up spec
At: 2026-12-24T19:09:11Z

Condition: Acceptance criteria ambiguous: which stops count as after stage 5b for the resume-command stderr line
Options: Only phase 2/3/5d stops; any stop once 5b succeeded
Chosen: Any stop occurring after open-spec-pr.sh --stage 5b returned success, including resume-mode stops
Why: Literal reading of 'any reason'
Reversibility: Reversible via PR review
At: 2026-12-24T19:09:11Z


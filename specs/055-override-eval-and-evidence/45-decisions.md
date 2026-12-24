Condition: Acceptance criteria ambiguous: which overrides get the shell-eval helper
Options: only the three named in Acceptance; every SPEC_*_CMD
Chosen: every SPEC_*_CMD read by run-spec-build.sh
Why: Problem 1 says 'used by every SPEC_*_CMD'; Acceptance lists examples, not a limit
Reversibility: reversible: revert call sites to direct invocation
At: 2026-12-24T17:53:03Z

Condition: Acceptance criteria ambiguous: exact evidence line format
Options: free text; exact 'tests gate: <command>' first line
Chosen: first line of tests-gate output is exactly 'tests gate: <resolved command>', on pass and fail
Why: informal gives this example; exact string is checkable
Reversibility: reversible: format string in one place
At: 2026-12-24T17:53:03Z

Condition: Acceptance criteria ambiguous: what counts as a package.json test / test:e2e script
Options: substring match anywhere; key inside the top-level scripts object
Chosen: key present in the top-level "scripts" object only
Why: most conservative: a 'test' string elsewhere (e.g. dependencies) must not trigger npm test
Reversibility: reversible: detector function only
At: 2026-12-24T17:53:03Z

Condition: Goal contract applicability
Options: emit 12-goal.md; omit and use SDD
Chosen: omit 12-goal.md (SDD)
Why: behavioural change, no numeric metric or pre-existing verifier on base branch
Reversibility: reversible: add 12-goal.md later
At: 2026-12-24T17:53:03Z

Condition: Design read
Options: write 15-design.md; skip
Chosen: Design: skipped (no UI surface)
Why: shell scripts only, no UI surface
Reversibility: reversible
At: 2026-12-24T17:53:03Z


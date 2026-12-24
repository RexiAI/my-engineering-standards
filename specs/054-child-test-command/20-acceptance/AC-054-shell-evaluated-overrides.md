# AC-054: Shell-evaluated `SPEC_*_CMD` overrides

## AC-054-17 — failing `&&` override fails the tests gate
Given a spec workspace where `SPEC_TEST_CMD` is `true && false`
When the `tests` gate runs
Then the gate exit status is non-zero

## AC-054-18 — passing `&&` override passes the tests gate
Given a spec workspace where `SPEC_TEST_CMD` is `true && true`
When the `tests` gate runs
Then the gate exit status is 0

## AC-054-19 — pipes and quoted arguments behave as written
Given a spec workspace where `SPEC_TEST_CMD` is `echo "a b" | grep -q "a b"`
When the `tests` gate runs
Then the gate exit status is 0
And the gate output file contains `a b`

## AC-054-20 — every override is shell-evaluated
Given a spec workspace where `SPEC_SECRETS_CMD` is `true && false`
And `SPEC_GOAL_CONTRACT_CMD` is `true && true`
When the local gates run
Then the `secrets` gate fails and the `goal-contract` gate passes
And every `SPEC_*_CMD` override variable read in `scripts/run-spec-build.sh` is invoked through `bash -c` with no unquoted direct expansion remaining
And a bare executable path override still receives its driver-supplied arguments

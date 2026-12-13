# AC-047: Mutation evidence without a mutation agent

## AC-047-12 — `mvp` plus `risk=standard` records a skip and does not run the tool
Given `scripts/run-mutation.sh --tier mvp --risk standard --evidence specs/NNN-slug/30-report.md`
When the script runs
Then it exits 0
And it writes `skipped (tier: mvp)` in the evidence block
And it does not invoke the mutation tool
Given `--tier mvp --risk high`
Then the script runs the scoped mutation pass, because a high-risk diff is never
skipped on a low tier

## AC-047-13 — Mutation runs on every higher or unknown tier
Given `--tier production`
Then the script runs the scoped mutation pass
Given `--tier multi-service`
Then the script runs the scoped mutation pass
Given `--tier unknown`
Then the script runs the scoped mutation pass
And an unknown tier is never recorded as a skip
And `--risk` defaults to `standard` when it is not passed

## AC-047-14 — The evidence block is complete and the exit code is preserved
Given a mutation run that ends with a failing score
When `--evidence specs/NNN-slug/30-report.md` is given
Then a `## Mutation testing` block is written
And it carries `command:`, `exit:`, `at:`, `score_covered:`,
`score_including_no_coverage:`, `threshold:`, and
`verdict: PASS|FAIL|SKIP`
And `verdict:` reads `FAIL`
And the script's own exit code is unchanged by writing the block
And `scripts/run-mutation.sh` is the only writer of that block; no agent writes
or rewrites it

## AC-047-15 — Defaults and the single entry point are unchanged
Given `scripts/run-mutation.sh`
Then its default threshold is `80`
And its default budget is `900` seconds
And `stryker` appears only in the script, its tests, and documentation
And no agent, command, or `.agents/skills/` file invokes Stryker directly
And `scripts/run-mutation.sh` is the only mutation entry point

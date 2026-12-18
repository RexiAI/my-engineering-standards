# AC-051-03: Goal contract and verifier templates

## AC-051-08 — GOAL template carries the required shape
Given `templates/GOAL.md` exists
When the template is read
Then its headings appear in order: `## Goal`, `## Verification`,
`## Guard metrics`, `## Fences`, `## Budget`, `## Delivery`
And it has placeholders for baseline, exact verifier command, a
`Verifier path:` line, `GOAL MET` and `NOT YET`, guard checks, and delivery
fields
And `## Fences` contains a fenced code block for paths that includes the
verifier path
And `## Budget` shows the defaults `30` attempts and `5` consecutive
non-improving attempts

## AC-051-09 — Verifier template checks fences and guards before the metric
Given `templates/goal-verify.sh`
When the script is read
Then it starts with `#!/usr/bin/env bash` and `set -euo pipefail`
And in its main sequence the fence check runs before the guard-metric check
And the guard-metric check runs before the primary-metric measurement
When a fence is violated
Then the script prints a line containing `FAIL:` and exits non-zero before the
guard-metric or primary-metric command runs
When a guard metric fails
Then the script exits non-zero before the primary-metric command runs

## AC-051-10 — Verifier template reports goal state with exit code
Given `templates/goal-verify.sh` runs with fences and guard metrics clean
When the primary metric meets the goal
Then it prints `GOAL MET` and exits `0`
When the primary metric does not meet the goal
Then it prints `NOT YET` and exits non-zero

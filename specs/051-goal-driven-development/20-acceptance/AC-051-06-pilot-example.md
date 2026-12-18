# AC-051-06: Worked endpoint-p95 example, pilot runbook, and practitioner source

## AC-051-20 — Worked endpoint-p95 goal contract example
Given `docs/spec-pipeline/goal-contract.md`
When the worked example is read
Then it is an endpoint-p95 goal contract for `cuadra-erp` using the six
required sections
And it states a baseline, a measurable target such as p95 below 200 ms with
100 concurrent users, and an exact verifier command
And it names a `Verifier path:` listed in `## Fences`, a fixed dataset/fixture,
and the `GOAL MET`/`NOT YET` tokens
And it has guard metrics, a fenced paths block, the budget defaults 30 and 5,
and the delivery fields

## AC-051-21 — Pilot runbook defines the real-project check
Given `docs/spec-pipeline/goal-contract.md`
When the pilot runbook is read
Then it uses `cuadra-erp` as the target project and says to confirm it has a
cheap repeatable verifier and a non-regression guard
And it lists the steps: write `00-informal.md`, run `/spec` and confirm
`12-goal.md`, run `/build`, check the baseline measurement, attempt records in
`50-attempts/`, kept/discarded decisions, the final verifier output in
`30-report.md`, and human review of the diff

## AC-051-22 — Article is recorded as a practitioner source
Given `docs/OFFICIAL_REFERENCES.md`
When its practitioner-sources table is read
Then it has a row for
`https://www.webreactiva.com/blog/goal-driven-development`
And the row describes what the source informed
And the trust note says it is a practitioner blog whose figures are cited from
other sources and not measured here

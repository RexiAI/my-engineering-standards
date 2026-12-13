# AC-046: ADR records the one-agent-per-task role change

## AC-046-01 — The ADR follows the mandated template
Given a change that deletes five pipeline agents and redefines the profile resolver
When the ADR for this spec is read
Then it carries `## Title`, `## Status`, `## Context`, `## Decision`,
`### Alternatives Considered`, `## Consequences`, `## Compliance`, and `## Notes`
in that order
And `## Status` reads `Proposed`

## AC-046-02 — The Decision section states every load-bearing choice
Given the ADR's `## Decision` section
Then it states the four-agent surface
And it states one implementing agent per task by default
And it states that split is limited to `standard`, `small`, and unknown classes, with a verifier at least as strong as the implementer when both classes are known (unknown pairs are recorded as `strength=unverified`)
And it states that `frontier` resolves to `single` on every conformance tier including `production` and `multi-service` (D2): extra safety on higher tiers comes from deterministic gates and human review, not from adding agents
And it states that this amends ADR 0020 — replacing the old tier-based `lite` refusal with capability-based `single`/`split` selection plus high-risk gates and human review
And it states that capability is declared per machine in gitignored config and never agent-self-assessed
And it states that mutation, deploy verification, and archiving become scripts with unchanged evidence artifacts
And it states that the dispatcher sequences through scripts instead of per-stage reasoning

## AC-046-03 — Rejected alternatives are recorded with a pro and a con
Given the ADR's `### Alternatives Considered` table
Then it lists keeping the eight-stage chain
And it lists letting the agent self-assess its capability class
And it lists adding a third build agent for high risk
And it lists converting `spec-pr-opener` into a script
And every listed alternative carries one pro and one con

## AC-046-04 — Consequences name the unchanged constraints and the index row resolves
Given the ADR is merged
When `docs/adr/README.md` is read
Then exactly one row links the new ADR with status `Proposed`
And the row's link target resolves to the new file
When `bash scripts/check-governance.sh` runs
Then it exits 0
And the ADR's `## Consequences` states that no gate or threshold changed
And it states that no model or provider id entered a general doc
And it states that ADR 0020 (as amended by this ADR) and ADR 0028 remain in force
And it states that `spec-pr-opener` remains the only push-capable agent
And it states that no agent can rewrite the gates: the builder's deny list covers every gate and evidence script, so evidence integrity is a boundary of the design

# Architecture Decision Record (ADR)

## Title

One implementing agent per task; split only when the model needs it

## Status

Proposed

## Context

The spec pipeline currently runs one implementation task through four agents
(Coder → Refactorer → Verifier → Mutation Runner), plus a separate Deploy
Verifier, on every spec and for every model. That is agents stacked on agents:
the measured anti-patterns are redundant review of intermediate work (+89 % cost
with no accuracy gain) and fixed specialist roles (+55 % mandatory delegation).
Neither improves the finished result when deterministic gates already re-run the
same checks.

The opposite mistake is also live: the only model-dependent choice today is a
tier-based `lite` refusal, not a statement about which model can hold a task
alone. Capability is never declared per machine, so the pipeline cannot tell a
seat that self-checks reliably from one that cannot.

The pipeline still needs real boundaries: the human review gate, the
information barrier between the informal spec and the builder, the Verifier's
independent evidence, and the sole push-capable PR Opener. Those are context and
permission boundaries. Refactorer, Mutation Runner, and Deployer are evidence
producers, and a deterministic script produces the same evidence for less cost.

## Decision

Adopt **one implementing agent per task**, and split only where the implementing
model class requires a second context.

1. **Four-agent surface.** The pipeline ships `spec-specifier`, `spec-builder`,
   `spec-verifier` (split mode only), and `spec-pr-opener`. The orchestrator
   stays as a thin dispatcher. Refactorer, Mutation Runner, Deployer, and UX
   Designer are retired as agents; the specifier loads a design skill when the
   design is not its own task.
2. **One implementing agent by default.** `spec-builder` absorbs the Coder and
   Refactorer duties as completion criteria: code, tests, structure gates, and
   script-recorded evidence are all part of done, not a later handoff.
3. **Split is exactly two build agents, and only for a reason.**
   `spec-builder` plus `spec-verifier` is the maximum build cast. Split is
   limited to `standard`, `small`, and unknown classes; it requires a verifier
   at least as strong as the implementer when both classes are known, and an
   unknown pair is recorded as `strength=unverified` rather than asserted
   equal. A third build agent is never selected; a request for one is refused.
4. **Decision D2: `frontier` resolves to `single` on every conformance tier**,
   including `production` and `multi-service`. Extra safety on higher tiers
   comes from deterministic gates (including mutation) and mandatory human
   review, not from adding agents. This **amends ADR 0020**: the old tier-based
   `lite` refusal is replaced by capability-based `single`/`split` selection
   plus tier-gated deterministic checks and high-risk gates with mandatory
   human review. Legacy `lite` and `full` tokens remain compatibility aliases
   for `split`; neither can regain a third agent.
5. **Capability is declared per machine, never self-assessed.** The implementer
   and verifier classes live in a gitignored per-machine config with a
   committed example. An agent asked whether it is strong enough has an
   incentive to answer yes, so the value comes from a file the agent cannot
   author and the resolver reads.
6. **Evidence stages become scripts with unchanged artifacts.** Mutation
   testing, deploy verification, and archiving move to scripted producers
   (`scripts/run-mutation.sh`, deploy verification, and the archive script).
   They record the same evidence files and verdicts; only the cast shrinks.
7. **The dispatcher sequences through scripts.** Mechanical ordering, profile
   resolution, decision logging, and archival are script calls. The dispatcher
   does not reason stage by stage, and no command or agent re-implements the
   profile decision.

High risk adds deterministic gates and `human_review=required`; it never adds
an agent. The agent count is a function of model class, not of risk.

### Alternatives Considered

| Alternative | Pros | Cons |
|-------------|------|------|
| Keep the eight-stage chain | No new resolver or capability config; the current chain is already proven | Redundant intermediate review measured at +89 % cost with no accuracy gain, and agent count is used as a substitute for gate and human review |
| Let the agent self-assess its capability class | No per-machine config, and the agent could adapt to context | Self-interested and unmeasurable: the agent choosing the cheaper solo path also benefits from it, so the answer is not evidence |
| Add a third build agent for high risk | More independent checks on the riskiest diffs | A third context does not substitute for a human reading the diff, and it breaks the two-agent ceiling the pipeline can reason about; the gates and human review are the safety |
| Convert `spec-pr-opener` into a script | One fewer agent and a mechanical push/PR step | Governance names it the sole T2 actor; a script holding push credentials widens the permission surface without a governance decision, so it needs its own ADR first |

## Consequences

- No gate or threshold changed: complexity stays ≤ 6, the mutation threshold
  stays 80, the remediation budget stays max 3 per phase, and the
  conformance-tier table is untouched.
- No model or provider id entered a general doc. Capability classes are abstract
  values; the real mapping stays in gitignored per-machine config.
- ADR 0020 (as amended by this ADR) and ADR 0028 (bounded mutation) remain in
  force.
- The commit/push carve-out still names `spec-pr-opener` only; it remains the
  sole push-capable agent, on `spec/NNN-slug`, after every configured gate is
  green.
- No agent can rewrite the gates: the builder's deny list covers every gate and
  evidence script, so evidence integrity is a boundary of the design.
- Easier: one implementation context and scripted evidence are cheaper, and the
  profile decision has one owner. Harder: capability must be declared per
  machine, and docs plus command surfaces must agree on the four surviving
  agents and the two profiles.

## Compliance

- `scripts/resolve-pipeline-mode.sh` is the only implementation of the
  class-to-profile decision and always resolves one or two implementing agents.
- `scripts/check-capability-env.sh` validates the committed capability example,
  the gitignored real file, and the no-vendor-token rule.
- The split strength guard refuses a weaker verifier and records the refusal;
  the risk detector adds gates and human review without adding agents.
- `scripts/check-orchestration.sh`, the agent and skill gates, and the
  governance check keep every cited path and role resolving.
- `docs/adr/README.md` indexes this record; the ADR requirement in
  `docs/GOVERNANCE.md` is satisfied before the role change merges.

## Notes

- 2026-12-13: Decision recorded for spec 046 (Part 1) and spec 047 (Part 2),
  which ship together on one branch. Part 1 lands the record, capability
  config, resolver, split guard, and risk detector; Part 2 executes the cast
  shrink.
- 2026-12-13: D2 confirmed — one implementing agent is enough on `production`
  and `multi-service` when the declared class is `frontier`; safety comes from
  gates plus human review.

# Lite mode (compatibility alias)

Index: `docs/SPEC_PIPELINE.md §Lite mode`. Profile rules:
`docs/spec-pipeline/harness-modes.md`. ADR:
`docs/adr/0020-pipeline-lite-mode.md`, as amended by
`docs/adr/0032-one-agent-per-task.md`.

`lite` is no longer a separate stage set. It is a compatibility alias for the
two-agent `split` profile: `lite` → `split` and `full` → `split`.

| Token | Profile | Implementing agents |
|---|---|---|
| `lite` | `split` | two (`implements=2`) |
| `full` | `split` | two (`implements=2`) |

Neither token adds an agent. Neither can select a third build agent, and
neither resolves to `single`.

## Selection

One script owns the decision: `scripts/resolve-pipeline-mode.sh`. It reads the
declared capability classes from the environment, applies the ordered rules in
`docs/spec-pipeline/harness-modes.md`, prints the profile, and appends one
entry to `specs/NNN-slug/45-decisions.md`. No command or agent re-implements
the mapping.

## What replaced the old tier refusal

ADR 0020 refused `lite` on `production`, `multi-service`, and an undetectable
tier. ADR 0032 (Decision D2) replaces that tier-based refusal with
capability-based `single`/`split` selection plus tier-gated deterministic
checks: a `frontier` implementer resolves to `single` on every conformance
tier, and extra safety on higher tiers comes from gates (including mutation)
and mandatory human review, not from adding agents.

High risk adds deterministic gates and `human_review=required`; it never adds
an agent. The resolver's exit codes are `0` (resolved and recorded) and `2`
(usage error, missing spec folder, or invalid/conflicting token).

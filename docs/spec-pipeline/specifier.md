# Specifier stage file (stage 1)

Index: `docs/SPEC_PIPELINE.md` — read §Stages and §Artifact layout. Everything
else this stage needs is in the section below.

## Scenario format

No Cucumber, no Gherkin runner, in any language — see
`docs/spec-pipeline/rationale.md §Why no BDD runner`.
Scenarios are structured markdown with stable IDs:

```markdown
# AC-002: Apply discount to a product

## AC-002-01 — Apply a percentage discount
Given a product with base price 100.00
And a percentage discount of 20
When the discount is applied
Then the effective price is 80.00

## AC-002-02 — Price cannot go below zero
Given a product with base price 10.00
And a fixed amount discount of 50.00
When the discount is applied
Then the effective price is 0.00
```

The Coder turns each scenario into a normal test in the project's existing test
framework, with the ID in the test name:

- Java: `shouldApplyPercentageDiscount_AC_002_01()`
- Go: `TestAC_002_01_ApplyPercentageDiscount`
- JS/TS: `it("AC-002-01: applies a percentage discount", ...)`

The ID is what `scripts/check-scenario-traceability.sh` greps for
(`docs/spec-pipeline/rationale.md §Why no scenario mutation`).

IDs are unique within a spec folder, not across folders: two in-flight specs
may both number a task 008 and emit `AC-008-02`. The Verifier therefore runs the
traceability gate with `--spec <NNN-slug>`, which traces only this spec's
scenarios (ADR 0029). Prefer the spec number as `NNN` (`AC-<spec>-<n>`) where it
fits; it keeps check 2 references unambiguous across folders.

## Goal contract (measurable-goal specs only)

Apply the command test: emit `specs/NNN-slug/12-goal.md` only when a yes/no verifier command can be written. If the verifier command cannot be written, omit `12-goal.md` and use SDD; never invent a verifier or a goal. The six
required sections are `## Goal`, `## Verification` (exact command, `Verifier
path:` line, fixed fixture/dataset, `GOAL MET` and `NOT YET`), `## Guard
metrics`, `## Fences` (fenced block with one path or glob per line, listing the
verifier path), `## Budget` (max attempts default 30, stall rule default 5
consecutive non-improving attempts, stop-and-report on exhaustion), and
`## Delivery` (before/after metric, kept/discarded attempts). The verifier path
must already exist on the base branch before the spec branch. The full contract
is `docs/spec-pipeline/goal-contract.md`. This does not change the
`10-tasks.md` or `20-acceptance/` format.

## Ambiguity — `BLOCKED`

Acceptance criteria must be checkable by reading code. When the informal spec
cannot be turned into checkable criteria for a task — mutually exclusive
requirements, or a missing decision that could only be filled by guessing — the
Specifier emits exactly one line:

```
BLOCKED — <one specific question>
```

Do not guess. It writes neither `10-tasks.md` nor `20-acceptance/` on that
path and stops. The `BLOCKED` path is conditioned on criteria that cannot be
made checkable; a spec whose criteria can be made checkable still produces both
artifacts.

In autopilot, `docs/SPEC_PIPELINE.md §Autopilot mode` converts the stop into
"choose the documented default, record it, continue": the Specifier chooses the
most conservative reversible default, records it in `45-decisions.md`, and
produces both artifacts. `agents/spec-specifier.md` carries the same rule, so
the stage file and the agent do not disagree.

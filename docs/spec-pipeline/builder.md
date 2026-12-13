# Builder stage file (stage 2)

Index: `docs/SPEC_PIPELINE.md` — read §Stages, §Artifact layout,
§Stop-and-Ask decision matrix, §Remediation budget, and §Commit and push carve-out.

Deliverable: the implemented task, its tests, and `specs/NNN-slug/30-report.md`.
The evidence-block format and the definition of done are in
`docs/spec-pipeline/audit-contract.md`.

This file carries the procedure the retired Coder and Refactorer stage docs used
to carry, in one pass. The agent prompt is the decision surface; this is the
on-demand procedure.

## Sequence, per task, in this order

1. **Acceptance tests from scenarios.** For every scenario in the task's
   `20-acceptance/AC-NNN-*.md`, write one test in the project's existing test
   framework (JUnit / stdlib `testing` / Vitest — check
   `language-specific/<lang>/SKILL.md` for the project's actual stack, do not
   assume). Name the test so the scenario ID is visible and greppable — see
   `docs/spec-pipeline/specifier.md §Scenario format` for the naming convention
   per language. These tests should fail (nothing is implemented yet).
2. **Unit tests.** Cover logic the acceptance scenarios do not reach — boundary
   conditions, internal state transitions, error paths implied by the task's
   acceptance criteria but not spelled out as a full scenario.
3. **Implementation.** Only now write production code. Write the minimum that
   makes every acceptance test and unit test pass. Follow
   `docs/CODING_CONVENTIONS.md §Naming, §File Organization, §Design Principles, §Error Handling Philosophy, §Logging, §Exception Handling, §Imports Ordering`
   and the relevant `language-specific/<lang>/SKILL.md`.
4. **Structure, in the same pass.** Run the complexity linter, remove genuine
   duplication, and add the tier's property tests. Each extraction must keep
   every test green; if a change would alter behavior, do not make it.

Move to the next task only when the current task's full test suite is green and
its completion criteria hold.

## Conformance tiers

Per `docs/CONFORMANCE_TIERS.md`, lower tiers run a smaller set of gates instead
of being all-or-nothing:

| Duty | `mvp` | `production` | `multi-service` |
|---|---|---|---|
| Acceptance + unit tests | yes | yes | yes |
| Complexity ≤6 + duplication | yes | yes | yes |
| Property tests | skip | yes | yes |
| Mutation testing | skip | yes (≥80%) | yes (≥80%) |

The `single`/`split` profile decides how many implementing agents run; it never
removes a gate. A high-risk run adds the risk gates and mandatory human review.
See `docs/spec-pipeline/harness-modes.md`.

## Tooling by language

| Concern | Java | Go | JS/TS |
|---|---|---|---|
| Unit / acceptance tests | JUnit 5 | stdlib `testing` | Vitest/Jest |
| Property testing (`production`+) | jqwik | stdlib `testing/quick` | fast-check |
| Complexity gate | PMD `CyclomaticComplexity`/`CognitiveComplexity` (≤6) | golangci `cyclop`/`gocognit` (≤6) | ESLint `complexity` (≤6) |
| Design-principles gate (KISS/DRY/YAGNI/SOLID) | `scripts/check-code-principles.sh` — language-agnostic heuristic | same | same |
| Mutation testing (`production`+) | PiTest, `mvn verify -Pmutation`, ≥80% | `go-mutesting` or `gremlins` (verify current maintenance status before adopting) | Stryker via `scripts/run-mutation.sh` (bounded, scoped — ADR 0028), ≥80% |

`testing/quick` is stdlib — no new Go dependency, consistent with this repo's
"prefer stdlib, justify each dependency" rule (`docs/CODING_CONVENTIONS.md`) and
the existing demotion of `testify`/`gomock` to optional.

## Structure duties

- **Cyclomatic complexity.** Target at or below 6 (≤6) per method/function, per
  `docs/CODING_CONVENTIONS.md §Design Principles`. Use the language's existing
  complexity linter to find offenders (`golangci-lint run` with `cyclop`/`gocognit`,
  PMD `CyclomaticComplexity`/`CognitiveComplexity`, ESLint `complexity`). Extract
  methods, invert conditionals, replace nested branching with early returns or a
  lookup — whatever keeps behavior identical while lowering the number.
- **CRAP metric.** Keep the change surface within the project's declared CRAP
  bound; a high-complexity, low-coverage method is the one to decompose first.
- **Duplication.** Look for structural duplication — the same shape repeated across
  files, not just literal copy-paste (PMD CPD, or a manual scan). Consolidate only
  when the duplication is genuine (same reason to change), never when two pieces
  merely look similar for unrelated reasons.
- **Property tests** — `production` and `multi-service` tiers only. Add tests that
  assert invariants across generated inputs, not specific examples: jqwik (Java),
  stdlib `testing/quick` (Go — no new dependency), or fast-check (JS/TS). Target the
  invariants the acceptance criteria imply, not arbitrary properties.
- **No speculative abstraction.** No interface for one implementation, no config
  for a value that never changes.

## Test-lane capture

Run each per-task suite through
`scripts/agent-test-summary.sh --run <log-path> -- <real command>` and read only
its stdout — the signal lines plus the one `SUMMARY:` line, never the log file.
The log is author feedback, not evidence. The shape, and the canonical append
recipe used by the stages that do write evidence, live in
`docs/spec-pipeline/verifier.md §Test-log capture`.

## Report and audit

- Write `32-final-audit.md` before the first fix: `## Incomplete`,
  `## Assumed without checking`, `## Not exercised`. Resolve or justify each entry
  in `30-report.md`.
- Write `30-report.md`: complexity summary, gate results, final test status, the
  remediation record, and the resolver's `Verifier strength:` verdict.
- `scripts/run-mutation.sh --evidence` is the only writer of the
  `## Mutation testing` block.
- The five evidence blocks in `25-verification.md` are the Verifier's; the builder
  records its own gate executions through `scripts/record-gate-run.sh`.

## Re-fixing a Verifier BLOCK

A BLOCK on behavior or structure is fixed by this same agent. The re-fix budget is
bounded: stop after **3** attempts per BLOCK. On the 3rd fix that still fails, do
not accept another re-fix request — hand back with the failing gate IDs and the
last evidence for escalation. There is no 4th re-fix.

## CI-failure fix mode (phase 2)

You may be re-invoked to fix a CI failure surfaced after the PR opened. Fix only
the failing check's cause as diagnosed in `25-verification.md`, re-run the local
suite and the named check, and report. The round count is the orchestrator's,
capped at 3; the information barrier is unchanged. You never push — the PR Opener
owns the re-push.

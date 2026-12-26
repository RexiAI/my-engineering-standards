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
   makes every acceptance test and unit test pass. When
   `specs/NNN-slug/15-design.md` exists, read it before writing UI code and
   verify every `Design Laws` consequence and `Watch item` for the task. Follow
   `docs/CODING_CONVENTIONS.md §Naming, §File Organization, §Design Principles, §Error Handling Philosophy, §Logging, §Exception Handling, §Imports Ordering`
   and the relevant `language-specific/<lang>/SKILL.md`.
4. **Structure, in the same pass.** Run the complexity linter, remove genuine
   duplication, and add the tier's property tests. Each extraction must keep
   every test green; if a change would alter behavior, do not make it.

Move to the next task only when the current task's full test suite is green and
its completion criteria hold.

## Principles budget (ADR 0037)

Run `scripts/principles-budget.sh` (base defaults to the merge-base with
origin's default branch) at task start and again after each task. The driver
also hands its output to you as `SPEC_PRINCIPLES_BUDGET`. Any file marked
`OVER` must not grow: put new code in a new module, or split the file first.
Under `-BaseRef` the `complexity-and-principles` gate FAILs a pre-existing god
file only when it grew — `scripts/principles-budget.sh --strict` predicts that
verdict. Gate defaults (stack-detected test command, change-scoped principles
gate, `opencode.json` bridge preflight) come from `scripts/spec-gate-defaults.sh`
and `scripts/check-opencode-bridge.sh`; do not write per-machine overrides.

## Tier gates

Per `docs/CONFORMANCE_TIERS.md`, lower tiers run a smaller set of gates instead
of being all-or-nothing:

| Duty | `mvp` | `production` | `multi-service` |
|---|---|---|---|
| Acceptance + unit tests | yes | yes | yes |
| Complexity ≤6 + duplication | yes | yes | yes |
| Property tests | skip | yes | yes |
| Mutation testing | skip | yes (≥80%) | yes (≥80%) |

A high-risk run adds the risk gates and mandatory human review; it never adds an
extra agent (ADR 0035).

## Language tooling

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

Test output is captured, never pasted. Run each per-task suite through
`scripts/agent-test-summary.sh --run "${TMPDIR:-/tmp}/pipeline/<slug>-<stage>-<check>.log" -- <real command>`
and read only its stdout (signal lines + `SUMMARY:`), never the log file. When
recording the full test suite in `25-verification.md`, append the full log with
this recipe:

```
{ printf '## Raw log: <check>\n\ncommand: %s\nexit: %s\nat: %s\n\n' "$CMD" "$XC" "$AT"; cat "$LOG"; } >> specs/NNN-slug/25-verification.md
```

The `## Evidence: <check>` body is the `SUMMARY:` line, the signal lines, and
`full log: §Raw log: <check>`. `command:` carries the real command verbatim
after `--`; `exit:` is the wrapped command's status, unchanged. For the suite the
pointer is `full log: §Raw log: full test suite`. Only the test-suite lane is
filtered: the design-principles gate and the complexity linters are invoked
directly, so every `FAIL` and `WARN` line must be recorded verbatim.

## Goal loop (when `12-goal.md` exists)

Full contract: `docs/spec-pipeline/goal-contract.md`. When
`specs/NNN-slug/12-goal.md` exists, run its verifier once before edits to
capture the baseline metric. For each attempt: change code, run the verifier,
keep the change only when the primary metric improves and guard metrics stay
green; otherwise discard it and restore the pre-attempt state from the
attempt's saved diff. Log every attempt.

The builder never edits `12-goal.md`, the verifier command/script, fenced
paths, or guard-metric tests. The verifier script must already exist on the
base branch before the spec branch; the goal-contract gate rejects a new,
untracked, or changed verifier path against the base ref.

Stop on `GOAL MET`, after `30` attempts, or after `5` consecutive
non-improving attempts, whichever comes first. Exhaustion stops the loop and
reports; it never continues automatically. This goal-loop budget is independent
of and does not consume the max-3 Phase 1/2/3 gate-failure remediation budgets.

Attempt records are one markdown file per attempt at
`specs/NNN-slug/50-attempts/NN-<slug>.md` (two-digit zero-padded attempt
number, lowercase kebab slug). Each file carries the labels `Strategy:`,
`Metric before:`, `Metric after:`, `Decision:` (`kept` or `discarded`),
`Files touched:`, and a `Diff:` fenced block containing the attempted patch
(empty block when the attempt changed no tracked file). Restore the pre-attempt
state from that saved diff before the next attempt. A new attempt adds a new
file; an existing attempt file is never overwritten.

When `12-goal.md` exists, `30-report.md` carries a `## Goal` section with the
baseline, final metric, attempt count, kept/discarded counts, and the final verifier output. The deterministic gate id `goal-contract` —
`scripts/check-goal-contract.sh` — validates the contract, attempt records,
report evidence, and fences.

## Report and audit

- Write `32-final-audit.md` before the first fix: `## Incomplete`,
  `## Assumed without checking`, `## Not exercised`. Resolve or justify each entry
  in `30-report.md`.
- Write `30-report.md`: complexity summary, gate results, final test status, the
  `## Goal` section when `12-goal.md` exists, and the remediation record.
- `scripts/run-mutation.sh --evidence` is the only writer of the
  `## Mutation testing` block.
- Record gate executions through `scripts/record-gate-run.sh`, including gate id
  `goal-contract` (`scripts/check-goal-contract.sh`) when `12-goal.md` exists.

## Re-fixing a local gate failure (phase 1)

A failure on behavior or structure is fixed by this same agent when
`scripts/run-spec-build.sh` hands back the failing gate IDs and evidence. The
re-fix budget is bounded: stop after **3** attempts per phase. On the 3rd fix
that still fails, do not accept another re-fix request — hand back with the
failing gate IDs and the last evidence for escalation. There is no 4th re-fix.

## CI-failure and deploy-failure fix mode (phases 2 and 3)

You may be re-invoked by `scripts/run-spec-build.sh` to fix a CI failure (phase 2)
or deploy failure (phase 3) surfaced after the PR opened. Fix only the failing
check's cause, re-run the local suite and the named check, and report. Each phase
counter is capped at 3; the information barrier is unchanged. You never push —
`scripts/open-spec-pr.sh` owns the re-push. If the failure is external (for
example CI billing or infrastructure) and you make no changes, the driver stops
after that one phase-2 attempt instead of consuming the remaining budget.

# Architecture Decision Record (ADR)

## Title

Child-repo gate defaults: principles budget, god-file ratchet, stack-detected tests, bridge preflight

## Status

Proposed

## Context

A Python/FastAPI child repo (standards submodule 1.63.0) hit three avoidable
failures in one `/build` run:

1. `spec-builder` added ~600 lines to 11 Python files that were already over the
   SRP god-file threshold (150 lines / 15 methods). It only learned this at the
   final `complexity-and-principles` gate and exhausted the Phase 1 budget (3/3).
   Under `-BaseRef`, any touch of a pre-existing god file FAILed with the same
   message as creating one, so the finding did not say what to do.
2. `scripts/run-spec-build.sh` defaulted the test gate to `bats scripts/tests`
   (this repo's layout, not the child's) and ran the principles gate repo-wide,
   failing on 32 untouched legacy files. The builder wrote per-machine
   `SPEC_TEST_CMD` / `SPEC_PRINCIPLES_CMD` overrides in `.envrc` that the running
   driver never picked up.
3. The child's `opencode.json` still listed ten retired agents (ADR 0035) and no
   `spec-builder`, so `opencode run --agent spec-builder` failed with
   "Agent not found" after the run had started.

## Decision

- **`scripts/principles-budget.sh [--changed] [--strict] [<base-ref>]`** lists
  every non-test source file that is OVER or NEAR (≥80%) the SRP thresholds,
  plus every changed file, with headroom and growth since the base.
  `run-spec-build.sh` runs it before the first builder invocation (exported as
  `SPEC_PRINCIPLES_BUDGET`) and appends it to the evidence whenever
  `complexity-and-principles` fails. `spec-builder` runs it at task start and
  after each task. It reuses the gate's own counter (`srp_method_count` in
  `scripts/gate-analysis-lib.sh`), so the budget and the gate cannot disagree.
- **God-file ratchet under `-BaseRef`** (`srp_emit_god`): a file already over the
  threshold at the base FAILs only when it grew (lines or methods), with
  `pre-existing god file grew by N lines, M methods: split it or move new code to
  a new module`. A touched god file that did not grow is a WARN. A file newly
  crossing the threshold FAILs as before. Without `-BaseRef` nothing changes.
  Thresholds are unchanged — fix the code, never the threshold.
- **`scripts/spec-gate-defaults.sh test-cmd|base-ref`**: the driver's test gate
  defaults to the detected stack (`pyproject.toml` → `uv run pytest` /
  `.venv/bin/python -m pytest` / `python3 -m pytest`, `package.json` → `npm test`,
  `go.mod`, `pom.xml`, Gradle, Cargo, then `bats scripts/tests`). The principles
  gate defaults to `-BaseRef <merge-base with origin's default branch>`.
  `SPEC_TEST_CMD`, `SPEC_PRINCIPLES_CMD`, and `SPEC_BASE_REF` still override.
- **`scripts/check-opencode-bridge.sh [opencode.json]`** fails when
  `spec-specifier` or `spec-builder` is missing, a retired agent is defined, or a
  `{file:...}` prompt does not exist, and prints the fix
  (`cp .standards/templates/opencode.json.bridge opencode.json`). The driver runs
  it as a preflight whenever it will invoke `opencode` agents; child CI can run
  it directly.

### Alternatives Considered

| Alternative | Pros | Cons |
|-------------|------|------|
| Raise the god-file threshold for legacy files | No builder friction | Changes a gate threshold; hides debt |
| Exempt pre-existing god files entirely under `-BaseRef` | Simple | Lets the exact incident recur (600 lines into god files) |
| Ratchet (chosen) | Debt cannot grow; untouched debt never blocks; actionable message | Splitting is required before adding to a god file |
| Prose-only guidance in `builder.md` | No code | Not deterministic — the builder already had the rules |

## Consequences

Child repos no longer need per-machine gate overrides. Adding code to a
pre-existing god file now fails with a specific instruction; adding it to a new
module passes. A stale bridge stops the run before any model spend.

## Compliance

`scripts/tests/child-repo-gate-defaults.bats` (fixture child repo) covers every
behavior; the existing `run-spec-build.bats` and principles suites stay green.

## Notes

- 2026-12-24: Decision recorded

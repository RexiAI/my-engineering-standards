# Architecture Decision Record (ADR)

## Title

Two-agent spec pipeline: retire orchestrator, verifier, and PR-opener agents

## Status

Proposed

## Context

ADR 0032 reduced the spec pipeline from eight agents to five (`spec-pipeline`,
`spec-specifier`, `spec-builder`, `spec-verifier`, and `spec-pr-opener`), turning
mutation testing, deploy verification, and archiving into deterministic scripts.
Even after that cut, three of the five remaining agents still run an LLM loop for
work that is either mechanical control flow or redundant with deterministic
gates:

1. **`spec-pipeline` (orchestrator)** runs a fixed, deterministic state machine:
   preflight, stage ordering, bounded max-3 retry counters, and script
   invocations. Spending an LLM context to dispatch fixed shell commands and
   single-target delegations adds handoff overhead, prompt-maintenance surface,
   and failure modes without adding judgment.
2. **`spec-verifier` (optional split-profile reviewer)** duplicates checks that
   deterministic scripts already run (`scripts/check-code-principles.sh`, full
   test suite, scenario traceability, mutation testing, and Self CI). ADR 0032
   already skips it in `single` mode for capable seats; keeping an entire agent,
   capability-class resolver, and split/single branch adds harness complexity for
   marginal value.
3. **`spec-pr-opener` (stage 5b/5d)** performs mechanical git operations:
   verifying preconditions (`spec/NNN-slug` branch, green `30-report.md`, green
   mutation evidence), committing per-task, committing `runs.jsonl`, pushing the
   spec branch, opening a draft PR, and running the stage-5d archive commit/push.
   ADR 0032 deferred scripting it only because moving the T2 remote-write
   carve-out out of `spec-pr-opener` requires an explicit governance ADR.

The two boundaries that genuinely require separate LLM contexts remain:

- **Before the human review gate (`spec-specifier`)**: reads `00-informal.md`,
  produces `10-tasks.md`, `20-acceptance/`, and (when applicable) `15-design.md`,
  then stops for human review.
- **After the human review gate (`spec-builder`)**: blind to `00-informal.md`,
  denied edit access to `20-acceptance/**` and all gate/evidence scripts, and
  responsible for tests, implementation, structure gates, and `30-report.md`.

## Decision

Collapse the spec pipeline to **two LLM agents** (`spec-specifier` and
`spec-builder`) backed by deterministic scripts for orchestration, verification
gates, and PR operations. This amends ADR 0032 and supersedes ADR 0034.

1. **Two-agent surface.** Retain only `spec-specifier` (Stage 1) and
   `spec-builder` (Stage 2). Retire `spec-pipeline`, `spec-verifier`, and
   `spec-pr-opener` from `agents/`, `opencode.json`, and `config/model.local.env.example`.
2. **Scripted T2 remote-write carve-out (`scripts/open-spec-pr.sh`).** Replace
   `spec-pr-opener` with a deterministic script that owns the sole remote-write
   carve-out previously held by `spec-pr-opener`. The script enforces the exact
   same preconditions programmatically before any commit or push:
   - current branch matches `spec/NNN-slug` (refuses `main`/`master` and all T3
     actions: no force-push, no merge, no tags, no branch deletion),
   - `30-report.md` exists and every configured gate (including mutation
     evidence) is recorded green,
   - conventional commits per task from `10-tasks.md`, with `runs.jsonl`
     committed only in the docs/archive commit,
   - opens a **draft** PR (stage 5b) and runs the archive commit/push after
     `40-deploy.md` is green (stage 5d).
   `spec-specifier` and `spec-builder` remain strictly T1 (`git push*` denied);
   neither agent ever holds remote-write authority.
3. **Deterministic orchestration.** Retire `spec-pipeline` as an LLM agent.
   `/spec` invokes `spec-specifier` directly (after running
   `scripts/judgment-preflight.sh`) and stops at the human review gate. `/build`
   and `/autopilot` execute through a deterministic driver script
   (`scripts/run-spec-build.sh`) that sequences `spec-builder`, deterministic
   local gates (tests, traceability, `scripts/check-code-principles.sh`,
   `scripts/run-mutation.sh --evidence`), `scripts/open-spec-pr.sh`, post-PR CI
   checks, `scripts/verify-production-deploy.sh`, and stage-5d archival — with
   the same bounded max-3 remediation counters for Phase 1 (local gates), Phase 2
   (CI), and Phase 3 (deploy).
4. **Deterministic verification replaces `spec-verifier`.** Gate enforcement
   relies on the existing mechanical scripts (`check-code-principles.sh`,
   traceability check, full test suite, `run-mutation.sh`, Self CI) plus human
   review of the draft PR. Remove the `single`/`split` profile branch and
   per-machine capability-class resolver (`scripts/resolve-pipeline-mode.sh`,
   `config/capability.local.env.example`) once no second build agent exists.
5. **Preserve all anti-gaming and governance boundaries.**
   - `spec-builder` keeps its `read` deny on `specs/*/00-informal.md` and `edit`
     denies on `specs/*/20-acceptance/**`, all gate configs, all
     `scripts/check-*.sh` / evidence / PR scripts (`scripts/open-spec-pr.sh`,
     `scripts/run-spec-build.sh`), `runs.jsonl`, and `45-decisions.md`.
   - The human review gate between Stage 1 and Stage 2 remains mandatory outside
     autopilot.
   - T3 prohibitions and the autopilot never-list are unchanged.

### Alternatives Considered

| Alternative | Pros | Cons |
|-------------|------|------|
| Keep 5 agents (`spec-pipeline` + 4 stages) | Zero migration work; keeps independent LLM verifier for weaker models | Retains 3 LLM contexts for mechanical dispatch, duplicated gate checks, and git/PR scripting; higher token cost and orchestration surface |
| 3 agents (keep `spec-pipeline`, script `spec-pr-opener`, drop `spec-verifier`) | Minimal change to `/spec` and `/build` entrypoints | Still pays an LLM orchestrator context to run a fixed sequential script |
| 1 agent (merge `spec-specifier` and `spec-builder`) | Lowest possible agent count | Collapses the human review gate and breaks the blind-to-informal-spec / immutable-acceptance-criteria boundary |

## Consequences

- **Easier:** Dramatically simpler mental model (two agents: Specifier and
  Builder), fewer model env vars to configure, zero orchestrator handoff drift,
  and deterministic, auditable commit/push/PR execution.
- **Harder:** The shell driver (`scripts/run-spec-build.sh`) and PR script
  (`scripts/open-spec-pr.sh`) must handle error reporting, Phase 1/2/3 retry
  routing back to `spec-builder`, and autopilot decision logging cleanly and
  portably across both OpenCode and Antigravity harnesses.
- **Trade-off accepted:** No second independent LLM verifier runs locally before
  the draft PR; local assurance rests on deterministic gates (tests,
  traceability, design principles, mutation) and post-PR review (`pr-review` +
  human review).
- **Governance update:** `docs/GOVERNANCE.md §Trust Tiers` must be updated to
  assign the T2 remote-write carve-out to `scripts/open-spec-pr.sh` (a
  gate-checked script, not an LLM agent) and remove the retired agents from the
  agent-to-tier table.

## Compliance

- `scripts/check-orchestration.sh` verifies every agent, script, skill, and doc
  reference resolves after the retired agents are removed.
- `scripts/check-model-env.sh` and `scripts/model-env.runtime-check.sh` verify
  `opencode.json` and `config/model.local.env.example` contain only the
  surviving agent seats (`spec-specifier`, `spec-builder`, `pr-review`) with no
  literal model IDs.
- `scripts/check-antigravity.sh` and `scripts/check-agent-line-cap.sh` pass for
  the updated agent set.
- Dedicated shell self-tests cover `scripts/open-spec-pr.sh` (refusing `main`,
  dirty/red `30-report.md`, missing mutation evidence, and T3 flags) and
  `scripts/run-spec-build.sh` (Phase 1/2/3 max-3 budget caps).

## Notes

- 2026-12-17: Decision recorded as Proposed for spec 049 (`049-two-agent-spec-pipeline`).
- Supersedes ADR 0034 (`spec-pipeline` delegation tool) and amends ADR 0032
  (further shrinking the cast from 4 stage agents + orchestrator to 2 agents +
  deterministic scripts).

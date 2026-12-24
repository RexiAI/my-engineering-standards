# 051-goal-driven-development

> Spec pipeline archive. Original source: `specs/051-goal-driven-development/` (deleted by this script).
> Archived: 2026-12-19

## Original ask

# 051 — Goal-Driven Development: a measurable-goal companion to the spec pipeline

Status: informal spec, raw material only. **Stage 1 for spec 051 has not been
run.** There is no `10-tasks.md` and no `20-acceptance/` here; those are written
by a later `/spec` pass, not by this file.

Source (practitioner article, not a peer-reviewed authority):
<https://www.webreactiva.com/blog/goal-driven-development> — Dani Primo,
"GDD vs SDD: Goal-Driven vs Spec-Driven Development con IA", Web Reactiva,
2026-11-29. Its external claims (OpenAI harness engineering, Karpathy
autoresearch, Claude Code `/goal`, Google Antigravity 2.0, Google's
"instructions to loops" post, the 36%→95% chain arithmetic) are cited by the
article, not independently measured here.

## What the article says

Goal-Driven Development (GDD) makes the unit of work a **verifiable outcome**,
not a list of instructions. Three pieces, always the same:

1. **Goal** — a checkable end state ("p95 of `GET /orders` < 200 ms", not
   "optimize the database").
2. **Verification** — one command a machine runs identically every time that
   answers yes or no.
3. **Limits** — what must not be touched, how many iterations are allowed, and
   when to stop and ask a human.

The contrast with Spec-Driven Development (SDD) is about **what governs the
process**:

| | SDD | GDD |
|---|---|---|
| Starting point | A specification | A measurable goal |
| Main artifact | Spec with requirements, scenarios, tasks | Goal contract: goal, verification, limits |
| Planning | Before coding | During the work, attempt by attempt |
| Who chooses the path | `10-tasks.md` tasks | The agent, inside the fences |
| When it ends | Agreed tasks/scenarios are built | The verifier proves the goal or the budget runs out |
| What stays behind | Living system specs | Experiment log: numbers, attempts, discards |
| Best terrain | Clear "what" to build | Uncertain path + measurable success |

Key practical claims worth borrowing:

- **The command test.** Before choosing GDD, try to write the command that
  answers yes/no. If it takes two minutes (`k6`, `tsc --noEmit`, a build-size
  check, an eval dataset), you have a goal. If not, it is a wish — use SDD.
- **SDD outside, GDD inside.** The spec defines what and the contract; each
  measurable requirement becomes a goal with its verifier; the agent works the
  goals in a loop; spec scenarios act as protection metrics; the spec is
  archived with final numbers as evidence.
- **Write the verifier before the goal.** If the verifier is hard to write, the
  goal was vague, and that is discovered at zero token cost.
- **Goodhart is the main risk.** An agent will satisfy the metric without
  solving the problem unless guarded. Five guards: a separate verifier the
  agent cannot edit; protection metrics that must not regress; fences on files
  and contracts (better enforced by tooling than prompt); a budget with stall
  detection; and human review of the numbers + diff at the end.
- **`/goal` evaluator mechanics.** In Claude Code the evaluator judges only the
  conversation and does not run commands or read files, so the goal condition
  must force the verifier's output into the conversation. (The article also
  notes Codex and OpenCode plugins differ.)
- **Good terrain:** latency, bundle size, type errors, accessibility,
  dependency replacement, RAG accuracy, prompt/skill improvement against evals.
- **Bad terrain:** taste ("make it prettier"), slow verifiers, and anything
  whose attempts have irreversible side effects (production data, emails,
  payments, migrations).

## Why this matters here

This repo already runs the two halves the article says should combine:

- **SDD is the default.** `docs/SPEC_PIPELINE.md` + `spec-specifier` +
  `spec-builder` turn an informal spec into numbered tasks (`10-tasks.md`),
  Given/When/Then scenarios (`20-acceptance/`), a gated implementation, a
  bounded remediation budget, mutation evidence, and a draft PR. That is
  exactly "SDD outside".
- **Loop engineering exists.** `docs/LOOP_ENGINEERING.md` defines loops,
  readiness levels (L0–L3), maker/checker split, budgets, safety denylist, and
  the human-review rule. The current scheduled loop
  (`skills/loop-triage/SKILL.md`) is L1 report-only and does not pursue a
  measured goal.
- **Deterministic verification exists.** `scripts/check-*.sh`, mutation
  testing, scenario traceability, and risk gates already provide
  machine-checked yes/no signals.
- **Evals exist.** `evals/` (ADR 0022) provides tasks, verifiers, rewards,
  oracles, and probes — the raw material for the article's "improve a
  skill/prompt with evals" use case. It is intentionally never loaded by the
  pipeline.

What is missing is the GDD layer itself: **a first-class goal contract**. Today
every spec is task-shaped, so a measurable problem (e.g. "reduce the stage
read cost", "cut the bundle", "make this check faster") has to be guessed into
implementation tasks before anyone measures it — the article's exact critique
of SDD on uncertain-path work. There is no goal contract, no reusable verifier
skeleton, no keep-or-discard experiment log, and no explicit Goodhart guard
pattern in the pipeline docs.

## Candidate incorporation points

### 1. Goal contract template · low cost, reusable everywhere

Add `templates/GOAL.md` with the shape the article recommends (aligned with the
six elements the article attributes to the Codex cookbook):

- **Goal** — measurable end state, current baseline.
- **How it is checked** — exact command, fixed dataset/fixture, expected
  tokens (`GOAL MET` / `NOT YET`).
- **Guard metrics** — things that must not regress (tests green, contract
  unchanged, response size, existing gates).
- **Constraints / fences** — paths and contracts the agent must not edit
  (`bench/`, `tests/`, the verifier script itself, acceptance scenarios).
- **Budget & stop condition** — max iterations, max wall time/tokens if
  available, and "stop after N attempts with no improvement and explain why".
- **Delivery** — before/after numbers, each strategy tried with its figure and
  kept/discarded status.

A companion log shape (`goal-log.tsv` or markdown table) makes the
"experiment record" explicit. This needs no pipeline change and can be piloted
by hand.

### 2. Reusable verifier skeleton · enforces the guard order

Add a template verifier (e.g. `templates/goal-verify.sh`) whose fixed order is:
fences first (`git diff` against forbidden paths), then guard metrics (tests),
then the primary metric, then print `GOAL MET` or `NOT YET`. The article's
point is that if the agent touches a fenced path, the verifier fails before
measuring anything. A concrete script can live in the consuming repo; the
template shows the contract.

### 3. `goal-loop` skill · the loop procedure

A small skill (e.g. `skills/goal-loop/SKILL.md`) describing the work cycle:

1. Read the goal contract; run the verifier once to capture the baseline.
2. Propose an attempt; make the change; run the verifier.
3. If it improves, keep it and log the strategy + metric; if not, discard it
   and restore the pre-attempt state; log it either way.
4. Stop when the verifier prints `GOAL MET`, the budget is exhausted, or the
   stall rule triggers; report numbers, diff, and discarded attempts.

It must say explicitly: never edit the verifier, fenced paths, or guard tests;
never treat the metric alone as proof; stop and ask on ambiguity or irreversible
effects. Per `docs/AGENTS_AND_SKILLS.md §Behavioral Validation`, validate it on
a real second task before calling it proven.

### 4. Spec-pipeline integration (SDD outside, GDD inside) · higher value, higher cost

For specs whose success is mechanically measurable, let Stage 1 emit a goal
contract alongside `10-tasks.md` / `20-acceptance/` (or mark a task type as
goal-driven). The existing acceptance scenarios become the guard metrics; the
verifier lives outside the agent's edit scope. Stage 2 runs the bounded loop
inside the existing Phase 1 remediation budget, records attempts in the report,
and the human gate still reviews the diff + numbers.

This touches pipeline roles/artifacts, so `docs/GOVERNANCE.md §ADR Requirement`
applies: an ADR is required before it merges. It must also respect: builder's
existing edit denies (`20-acceptance/**`, gate/driver scripts), no auto-merge,
no skip of the human gate, and a new budget counter only if documented (the
article suggests up to ~30 attempts; the repo currently caps remediation at 3
per phase — the relationship must be decided, not guessed).

### 5. Loop engineering integration · later

Extend `docs/LOOP_ENGINEERING.md` with a goal-contract primitive and the
Goodhart guard list (separate verifier, protection metrics, fences, budget +
stall detection, human review). This could unlock a future L2 optimization
loop that keeps or reverts changes by metric — but spec 048 already records
that token/time telemetry has no producer yet, so any budget that depends on
tokens or wall time is blocked until that prerequisite is fixed. Iteration
count is measurable today; token/time budgets are not. Also remember the
standing rule: a new pattern never skips L1 on a production repo.

### 6. Eval-driven hillclimb for skills/prompts · separate follow-up

The article's most novel use case — change a skill or prompt, run it against
~20 eval scenarios, keep only what improves — maps directly onto `evals/`.
It should be its own spec, and it must preserve the `evals/` boundary from
`evals/README.md` and ADR 0022 (no pipeline file may reference `evals/`).

### 7. Docs-only explainer · cheapest

Record GDD vs SDD, the command test, and the guard list in docs (plus an
`OFFICIAL_REFERENCES.md` practitioner-source entry) without adding machinery.
Useful as a decision aid; does not change behavior.

## Recommendation (reviewed 2026-12-18)

Human review resolved the open questions:

1. **Scope — pipeline integration.** Wire the goal contract into
   `spec-specifier` (Stage 1) and `spec-builder` (Stage 2). Do not ship a
   standalone `/goal` skill as the primary path.
2. **Pilot — a real project with a measurable endpoint goal.** Validate on a
   real project by generating a goal and testing it, for example: "this
   endpoint must be at p95 < 200 ms with 100 concurrent users". The worked
   example and pilot procedure use an endpoint p95 goal.
3. **Artifact — separate file.** The goal contract is
   `specs/NNN-slug/12-goal.md`, separate from `10-tasks.md`. It keeps
   `20-acceptance/` untouched and does not become a task type inside
   `10-tasks.md`.
4. **Budget — own counter, article defaults.** The inner goal loop has its own
   budget: **max 30 attempts** and **stop after 5 consecutive attempts without
   primary-metric improvement**. It sits alongside — and does not consume —
   the existing max-3 Phase 1/2/3 gate-failure remediation budgets. Exhaustion
   stops the loop and reports; it never continues automatically.
5. **Attempt retention — markdown files in a separate folder.** Each attempt is
   one markdown file in `specs/NNN-slug/50-attempts/` (for example
   `01-<slug>.md`), recording the strategy, metric before/after, decision
   (kept/discarded), and files touched.
6. **Spec number — provisional 051.** Wait for the unmerged 049/050 branches to
   land before fixing the number; renumber if they claim 051.

### Implementation shape

- **Stage 1:** `spec-specifier` applies the command test; when it passes, it
  writes `12-goal.md` alongside `10-tasks.md` and `20-acceptance/`. When it
  fails, it omits `12-goal.md` — no guessing.
- **Stage 2:** `spec-builder` reads `12-goal.md`, captures the baseline, runs
  the bounded loop, writes one `50-attempts/NN-<slug>.md` per attempt, and
  reports before/after numbers plus kept/discarded attempts in `30-report.md`.
- **Deterministic enforcement:** a goal-contract gate validates the contract
  shape and checks the diff against the contract's fences before measuring.
  Adding this gate needs the ADR required by `docs/GOVERNANCE.md`.
- **Pilot:** a worked endpoint-p95 example plus a pilot runbook in the repo,
  then run one real project through `/spec` + `/build` to prove the flow.

## Second review decisions (2026-12-18)

- Goal evidence survives archive: `12-goal.md` plus a `50-attempts/` summary
  are embedded in `docs/changes/NNN-slug.md`.
- The contract requires a `Verifier path:` line, and the gate requires that
  path to appear inside `## Fences`.
- Discarded attempts are restored from a diff embedded in the attempt markdown;
  no sibling patch files.
- The goal-contract gate enforces the `## Goal` section in `30-report.md` when
  that report exists.
- Pilot project: `cuadra-erp`.

## Tasks

# 051 — Tasks: Goal-Driven Development pipeline integration

Design: skipped (no UI surface)

Numbering note: `051` is provisional until the unmerged 049/050 branches land.
Renumber the spec folder, branch, and scenario IDs if they claim `051`.

## Task 1 — ADR 0036: goal-driven mode as a bounded inner loop in the spec pipeline

Add `docs/adr/0036-goal-driven-pipeline-mode.md` from `templates/ADR.md` and
index it in `docs/adr/README.md`. Governance requires an ADR because this adds
a pipeline artifact, a builder procedure, and a gate id.

Acceptance criteria:

- `docs/adr/0036-goal-driven-pipeline-mode.md` exists with the template's
  headings in order: `## Title`, `## Status`, `## Context`, `## Decision`,
  `### Alternatives Considered`, `## Consequences`, `## Compliance`,
  `## Notes`. Status is `Proposed`.
- `## Decision` states, in full sentences: GDD is a bounded inner loop inside
  the SDD spec pipeline (`SDD outside, GDD inside`); the goal contract is the
  separate artifact `specs/NNN-slug/12-goal.md`; attempt records are markdown
  files under `specs/NNN-slug/50-attempts/`; the inner-loop default budget is
  max 30 attempts and stop after 5 consecutive non-improving attempts, and it
  is independent of the max-3 Phase 1/2/3 remediation budgets; the new
  deterministic gate id is `goal-contract`; the builder may not edit
  `12-goal.md`, the verifier, or fenced paths; the human gate, human PR review,
  and no-auto-merge rules are unchanged.
- `### Alternatives Considered` is a table with at least four rows: standalone
  `/goal` skill, loop-engineering L2 optimization loop, eval-driven hillclimb,
  docs-only explainer — each with pros and cons.
- `docs/adr/README.md` has a row for `0036` linking
  `0036-goal-driven-pipeline-mode.md` with status `Proposed`.

## Task 2 — Goal contract artifact contract and Specifier rules

Add the shared contract doc `docs/spec-pipeline/goal-contract.md` and update
the Stage 1 docs to emit `12-goal.md` only when the command test passes.

Acceptance criteria:

- `docs/spec-pipeline/goal-contract.md` exists and states the command test:
  emit `12-goal.md` only when a yes/no verifier command can be written; if it
  cannot, omit `12-goal.md` and use SDD — never invent a verifier or goal.
- The contract doc defines the six required sections and their content:
  `## Goal` (measurable target and baseline), `## Verification` (exact command,
  fixed fixture/dataset, success token `GOAL MET`, failure token `NOT YET`),
  `## Guard metrics` (checks that must stay green), `## Fences` (a fenced code
  block with one path/glob per line), `## Budget` (max attempts default 30,
  stall rule default 5 consecutive non-improving attempts, stop-and-report on
  exhaustion), and `## Delivery` (before/after metric, kept/discarded attempts).
- `docs/SPEC_PIPELINE.md` §Artifact layout lists `12-goal.md` as the optional
  Stage 1 goal contract (measurable-goal specs only) and `50-attempts/` as the
  Stage 2 attempt-record folder (one markdown file per attempt). The shared
  files list in §Stage files names `docs/spec-pipeline/goal-contract.md`.
- `docs/spec-pipeline/specifier.md` carries the command-test emission rule and
  the six required sections; it does not alter the `10-tasks.md` or
  `20-acceptance/` format.
- `agents/spec-specifier.md` names `12-goal.md` as an optional Stage 1 output
  and the agent file remains under the 120-line prompt cap
  (`scripts/check-agent-line-cap.sh`).

## Task 3 — Goal contract and verifier templates

Add `templates/GOAL.md` and `templates/goal-verify.sh` as the reusable shapes
for a consuming repo.

Acceptance criteria:

- `templates/GOAL.md` contains the six headings in order — `## Goal`,
  `## Verification`, `## Guard metrics`, `## Fences`, `## Budget`,
  `## Delivery` — with placeholders for baseline, exact verifier command,
  `GOAL MET`/`NOT YET`, guard checks, a fenced path list, budget defaults
  30 and 5, and delivery fields.
- `templates/goal-verify.sh` starts with `#!/usr/bin/env bash` and
  `set -euo pipefail`, and its main sequence checks in this order: (1) fences
  via git diff, (2) guard metrics, (3) primary metric.
- A fence violation prints a line containing `FAIL:` and exits non-zero without
  running the guard or metric commands; a guard-metric failure exits non-zero
  before running the primary metric command.
- When the primary metric meets the goal the script prints `GOAL MET` and exits
  0; when it does not, it prints `NOT YET` and exits non-zero.

## Task 4 — Builder goal loop, attempt records, permissions, and report

Update Stage 2 to run the bounded goal loop when `12-goal.md` exists.

Acceptance criteria:

- `docs/spec-pipeline/builder.md` has a goal-loop section: when `12-goal.md`
  exists, run the verifier once before edits to capture the baseline; for each
  attempt change code, run the verifier, keep the change only when the primary
  metric improves and guard metrics stay green, otherwise discard it and
  restore the pre-attempt state; log every attempt.
- The builder never edits `12-goal.md`, the verifier command/script, fenced
  paths, or guard-metric tests.
- The loop stops on `GOAL MET`, after 30 attempts, or after 5 consecutive
  non-improving attempts (whichever comes first). Exhaustion stops the loop and
  reports; it never continues automatically. This budget is independent of and
  does not consume the max-3 Phase 1/2/3 gate-failure remediation budgets.
- Attempt records are one markdown file per attempt at
  `specs/NNN-slug/50-attempts/NN-<slug>.md` (two-digit zero-padded attempt
  number, lowercase kebab slug). Each file carries the labels `Strategy:`,
  `Metric before:`, `Metric after:`, `Decision:` (`kept` or `discarded`),
  `Files touched:`, and a `Diff:` fenced block containing the attempted patch
  (empty block when the attempt changed no tracked file). The builder restores
  the pre-attempt state from that saved diff before the next attempt. A new
  attempt adds a new file; an existing attempt file is not overwritten.
- `docs/spec-pipeline/builder.md` and `docs/spec-pipeline/audit-contract.md`
  require `30-report.md` to carry a `## Goal` section when `12-goal.md` exists:
  baseline, final metric, attempt count, kept/discarded counts, and the final
  verifier output.
- `agents/spec-builder.md` states the goal-loop rules and the never-edit rule
  and stays under the 120-line cap.
- `opencode.json` and `agents/spec-builder.md` deny the builder editing
  `specs/*/12-goal.md` and `**/goal-verify*`; `specs/*/50-attempts/**` remains
  writable by the builder.

## Task 5 — Deterministic goal-contract gate wired into the pipeline

Add `scripts/check-goal-contract.sh` and wire it into the local gates as gate
id `goal-contract`.

Acceptance criteria:

- `scripts/check-goal-contract.sh` is executable and accepts
  `<slug> [SPECS_DIR]` plus an optional `--base <ref>` (default
  `SPEC_BASE_REF` or `main`).
- When `specs/<slug>/12-goal.md` does not exist the script exits 0 and reports
  that there is no goal contract; a spec without a goal contract never fails
  this gate.
- When `12-goal.md` exists the script fails (exit 1) with explicit `FAIL`
  lines for: a missing or empty required section; a missing or empty
  `Verifier path:` line in `## Verification`; a verifier path not listed in
  `## Fences`; missing `GOAL MET` or `NOT YET` token in `## Verification`; an
  empty `## Fences` block; a `## Budget` without an attempt cap and stall
  rule; missing attempt-record labels or an invalid `Decision:` in any
  `50-attempts/*.md`; or, when `30-report.md` exists, a missing or empty
  `## Goal` section.
- The script checks the diff against the `## Fences` paths (tracked changes
  against the base ref plus untracked files) before reporting a pass: if a
  fenced path changed it exits 1 and names the path. If the base ref cannot be
  resolved it exits 2 (fail closed), never 0.
- `scripts/run-spec-build.sh` runs `goal-contract` in the local gate set:
  `run_one_local_gate` has a `goal-contract` case calling the script with the
  slug; `run_phase1_loop` includes it in the gates array; the script supports
  the `SPEC_GOAL_CONTRACT_CMD` override used by tests.
- `commands/build.md`, `agents/spec-builder.md`, and
  `docs/spec-pipeline/builder.md` name gate id `goal-contract` and
  `scripts/check-goal-contract.sh`; `scripts/tests/run-spec-build.bats` stubs
  the script and asserts the gate is executed.

## Task 6 — Worked endpoint-p95 example, pilot runbook, and practitioner source

Document how to apply the flow to a real project and record the article source.

Acceptance criteria:

- `docs/spec-pipeline/goal-contract.md` carries a worked endpoint-p95 goal
  contract example for the `cuadra-erp` pilot: baseline, measurable target
  (for example p95 below 200 ms with 100 concurrent users), exact verifier
  command, `Verifier path:`, fixed dataset fixture, guard metrics, fences
  block, budget defaults, and delivery fields.
- `docs/spec-pipeline/goal-contract.md` carries a pilot runbook using
  `cuadra-erp` as the target project: confirm it has a cheap repeatable
  verifier and a non-regression guard; write `00-informal.md`; run `/spec` and
  confirm `12-goal.md`; run `/build`; check baseline measurement, attempt
  records in `50-attempts/`, kept/discarded decisions, final verifier output in
  `30-report.md`, and human review of the diff.
- `docs/OFFICIAL_REFERENCES.md` practitioner-sources table adds a row for
  <https://www.webreactiva.com/blog/goal-driven-development> describing what it
  informed and a trust note stating it is a practitioner blog whose figures are
  cited from other sources, not measured here.

## Task 7 — Archive goal evidence into the long-lived change record

Extend `scripts/archive-spec.sh` so a finished goal-driven spec keeps its
experiment evidence in `docs/changes/NNN-slug.md` when the spec folder is
removed.

Acceptance criteria:

- When `12-goal.md` exists, `scripts/archive-spec.sh` embeds the goal contract
  content in `docs/changes/NNN-slug.md` (the existing top-level `NN-*.md`
  artifact handling covers the file; the archive proves the content is there).
- When `50-attempts/*.md` exist, the archive adds a `## Goal attempts` section
  listing each attempt in order with its strategy, metric before/after, and
  decision (`kept`/`discarded`).
- Specs without `12-goal.md` archive unchanged — no empty goal sections.
- `scripts/tests/` covers the archive output for a goal-driven spec and for a
  non-goal spec.

## Resolved questions (2026-12-18)

1. **Archive retention** — default: yes; Task 7 embeds the goal contract and a
   `50-attempts/` summary in the archived change record.
2. **Verifier path protection** — default: yes; `## Verification` requires a
   `Verifier path:` line and the gate checks it is listed in `## Fences`.
3. **Discard mechanism** — default: embed the attempted diff in a fenced block
   inside `50-attempts/NN-<slug>.md`; restore from it.
4. **Report evidence enforcement** — default: yes; the goal-contract gate fails
   when `30-report.md` exists without `## Goal`.
5. **Pilot project** — `cuadra-erp` (endpoint p95 example in the worked example
   and pilot runbook).

## Acceptance scenarios

## AC-051-01 — ADR follows the template and is indexed
## AC-051-02 — ADR Decision states the integration contract
## AC-051-03 — ADR considers the deferred alternatives
## AC-051-04 — Contract doc states the command test and emission rule
## AC-051-05 — Contract doc defines the six sections and tokens
## AC-051-06 — Artifact layout lists the goal artifacts
## AC-051-07 — Specifier stage and agent carry the emission rule
## AC-051-08 — GOAL template carries the required shape
## AC-051-09 — Verifier template checks fences and guards before the metric
## AC-051-10 — Verifier template reports goal state with exit code
## AC-051-11 — Builder runs the bounded keep-or-discard loop
## AC-051-12 — Stop conditions and independent budget
## AC-051-13 — Attempt records are one markdown file per attempt
## AC-051-14 — Report carries the goal evidence
## AC-051-15 — Builder permissions and prompt cap
## AC-051-16 — Gate is a no-op without a goal contract
## AC-051-17 — Gate rejects a malformed goal contract
## AC-051-18 — Gate checks fences before passing and fails closed without a base
## AC-051-19 — Gate is wired into the build driver and gate lists
## AC-051-20 — Worked endpoint-p95 goal contract example
## AC-051-21 — Pilot runbook defines the real-project check
## AC-051-22 — Article is recorded as a practitioner source
## AC-051-23 — Archive preserves the goal contract and attempt summary

## Verification

# Verification — 051-goal-driven-development

Overall verdict: PASS

## Evidence: scenario traceability

command: bash scripts/check-scenario-traceability.sh --spec 051-goal-driven-development
exit: 0
at: 2026-12-18T11:43:16Z

Scenario IDs found: 23 live, 758 archived

PASS AC-051-01 — traced to a test
PASS AC-051-02 — traced to a test
PASS AC-051-03 — traced to a test
PASS AC-051-04 — traced to a test
PASS AC-051-05 — traced to a test
PASS AC-051-06 — traced to a test
PASS AC-051-07 — traced to a test
PASS AC-051-08 — traced to a test
PASS AC-051-09 — traced to a test
PASS AC-051-10 — traced to a test
PASS AC-051-11 — traced to a test
PASS AC-051-12 — traced to a test
PASS AC-051-13 — traced to a test
PASS AC-051-14 — traced to a test
PASS AC-051-15 — traced to a test
PASS AC-051-16 — traced to a test
PASS AC-051-17 — traced to a test
PASS AC-051-18 — traced to a test
PASS AC-051-19 — traced to a test
PASS AC-051-20 — traced to a test
PASS AC-051-21 — traced to a test
PASS AC-051-22 — traced to a test
PASS AC-051-23 — traced to a test


✔ Scenario traceability check: every scenario traced, every reference resolves.

## Evidence: full test suite

command: scripts/agent-test-summary.sh --run /tmp/opencode/full-test-2.log -- bats scripts/tests
exit: 0
at: 2026-12-18T12:09:17Z

SUMMARY: mode=run exit=0 signal=0 log_lines=1430 log=/tmp/opencode/full-test-2.log
1..1429
ok 1 AC-001-01: Harness runs a passing bats test (TAP ok)
ok 1429 AC-044-16-08: repo gates stay green and no weights are tracked

## Evidence: complexity gate

command: bash scripts/check-code-principles.sh
exit: 0
at: 2026-12-18T11:39:59Z

Checking design principles in: . (tier: mvp)
PASS Complexity/KISS (java): no violations found
PASS Complexity/KISS (python): no violations found
PASS YAGNI (go): no premature abstractions detected
PASS YAGNI (node): no premature abstractions detected
PASS YAGNI (python): no premature abstractions detected
PASS SOLID-SRP (java): no oversized files
PASS SOLID-SRP (go): no oversized files
PASS SOLID-SRP (node): no oversized files
PASS SOLID-SRP (python): no oversized files
PASS SOLID-OCP (java): no large type-dispatch chains
PASS SOLID-OCP (go): no large type-dispatch chains
PASS SOLID-OCP (node): no large type-dispatch chains
PASS SOLID-OCP (python): no large type-dispatch chains
PASS SOLID-LSP (java): no heavy instanceof dispatch
PASS SOLID-LSP (node): no heavy instanceof dispatch
PASS SOLID-LSP (python): no heavy isinstance dispatch
PASS SOLID-ISP (java): no fat interfaces
PASS SOLID-ISP (node): no fat interfaces
PASS SOLID-ISP (python): no fat interfaces
PASS SOLID-DIP (java): no domain→infrastructure imports
PASS SOLID-DIP (go): no domain→infrastructure imports
PASS SOLID-DIP (node): no domain→infrastructure imports
PASS SOLID-DIP (python): no domain→infrastructure imports
PASS SOLID-DIP (rust): no domain→infrastructure imports
PASS Component-per-file: no violations
✔ Design-principles check: 0 FAIL(s), 74 WARN(s).

## Evidence: design-principles gate

command: bash scripts/check-code-principles.sh
exit: 0
at: 2026-12-18T11:39:59Z

WARN Method body >20 lines (go): ./ci/templates/go-saga-lint.go:45:71:main:KISS_LINES=28
WARN Method body >20 lines (go): ./ci/templates/go-saga-lint.go:101:124:checkCompensationPairs:KISS_LINES=25
WARN Method body >20 lines (node): ./skills/hallmark/site/examples/cobalt-01/script.js:111:242::KISS_LINES=38
WARN Possible duplication (3x identical 4-line block, first at ./ci/templates/eslint-saga-rules/saga-compensation.js:115): type: "problem", /docs: { /description: /meta: {
WARN Possible duplication (3x identical 4-line block, first at ./ci/templates/eslint-saga-rules/saga-compensation.js:132): schema: [], /}, /create(context) { /},
WARN Possible duplication (2x identical 4-line block, first at ./ci/templates/eslint-saga-rules/saga-compensation.js:133): }, /create(context) { /return { /schema: [],
WARN Possible duplication (2x identical 4-line block, first at ./ci/templates/eslint-saga-rules/saga-compensation.js:135): return { /CallExpression(node) { /if (!isSagaStepCall(node)) return; /create(context) {
WARN Possible duplication (2x identical 4-line block, first at ./ci/templates/archunit/OutboxArchRules.java:122): public boolean test(JavaClass javaClass) { /String name = javaClass.getSimpleName(); /return BROKER_SUFFIXES.stream().anyMatch(name::endsWith); /@Override
WARN Possible duplication (2x identical 4-line block, first at ./ci/templates/eslint-saga-rules/saga-compensation.js:242): node, /messageId: "directBrokerCall", /data: { name }, /context.report({
WARN Possible duplication (2x identical 4-line block, first at ./ci/templates/eslint-saga-rules/saga-compensation.js:243): messageId: "directBrokerCall", /data: { name }, /}); /node,
WARN Possible duplication (2x identical 4-line block, first at ./ci/templates/archunit/OutboxArchRules.java:4): import com.tngtech.archunit.lang.ArchRule; /import com.tngtech.archunit.lang.ConditionEvents; /import com.tngtech.archunit.lang.SimpleConditionEvent; /import com.tngtech.archunit.lang.ArchCondition;
WARN Possible duplication (2x identical 4-line block, first at ./ci/templates/go-saga-lint.go:182): for _, file := range pkg.Files { /for _, decl := range file.Decls { /fn, ok := decl.(*ast.FuncDecl) /violations := 0
WARN Possible duplication (2x identical 4-line block, first at ./ci/templates/go-saga-lint.go:105): for _, decl := range file.Decls { /fn, ok := decl.(*ast.FuncDecl) /if !ok { /for _, file := range pkg.Files {
WARN Empty method body (java): ./ci/templates/archunit/OutboxArchRules.java:30
WARN Empty method body (java): ./ci/templates/archunit/SagaArchRules.java:33
WARN Comments: commented-out code (./scripts/check-code-principles.selftest.sh:641)
WARN Comments: section-divider comment (./scripts/check-code-principles.selftest.sh:639)
WARN Comments: comment restates the following line (./scripts/tests/gate-telemetry.selftest.sh:150)
WARN Comments: commented-out code (./scripts/antigravity-pretool-guard.sh:8)
WARN Comments: commented-out code (./scripts/check-bats-assertions.sh:21)
WARN Comments: TODO/FIXME without an issue reference (./scripts/gate-clean-code-lib.sh:97)
WARN Comments: commented-out code (./scripts/verify-production-deploy.sh:34)
WARN Comments: commented-out code (./scripts/verify-production-deploy.sh:43)
WARN Comments: commented-out code (./scripts/check-code-principles.sh:58)
WARN Comments: commented-out code (./scripts/check-code-principles.sh:121)
WARN Comments: TODO/FIXME without an issue reference (./scripts/check-code-principles.sh:57)
WARN Comments: attribution comment (./scripts/check-code-principles.sh:59)
WARN Comments: commented-out code (./scripts/pr-size-gate.sh:25)
WARN Comments: commented-out code (./scripts/lint-outbox-schema.sh:13)
WARN Comments: commented-out code (./scripts/lint-outbox-schema.sh:22)
WARN Comments: TODO/FIXME without an issue reference (./scripts/check-saga-timeouts.sh:185)
WARN Comments: commented-out code (./scripts/run-mutation.sh:34)
WARN Comments: commented-out code (./scripts/run-mutation.sh:38)
WARN Comments: section-divider comment (./scripts/ci-smoke-test.sh:51)
WARN Comments: section-divider comment (./scripts/ci-smoke-test.sh:53)
WARN Comments: section-divider comment (./scripts/ci-smoke-test.sh:90)
WARN Comments: section-divider comment (./scripts/ci-smoke-test.sh:92)
WARN Comments: section-divider comment (./scripts/ci-smoke-test.sh:132)
WARN Comments: section-divider comment (./scripts/ci-smoke-test.sh:134)
WARN Comments: section-divider comment (./scripts/ci-smoke-test.sh:149)
WARN Comments: section-divider comment (./scripts/ci-smoke-test.sh:151)
WARN Comments: commented-out code (./scripts/check-loop-files.sh:10)
WARN Comments: section-divider comment (./scripts/init-ci.sh:6)
WARN Comments: section-divider comment (./scripts/init-ci.sh:45)
WARN Comments: commented-out code (./scripts/run-spec-build.sh:6)
WARN Comments: commented-out code (./scripts/run-spec-build.sh:13)
WARN Comments: commented-out code (./scripts/check-loop-triage.sh:39)
WARN Comments: commented-out code (./scripts/check-loop-triage.sh:49)
WARN Comments: commented-out code (./scripts/check-loop-triage.sh:67)
WARN Comments: commented-out code (./scripts/token-stats.sh:10)
WARN Comments: commented-out code (./scripts/check-agent-loading.sh:13)
WARN Comments: commented-out code (./scripts/agent-test-summary.sh:45)
WARN Comments: commented-out code (./scripts/test-run-reuse.sh:41)
WARN Comments: commented-out code (./scripts/guard-env.sh:23)
WARN Comments: commented-out code (./scripts/check-ci-sweeper.sh:37)
WARN Comments: commented-out code (./scripts/detect-risk-profile.sh:18)
WARN Comments: commented-out code (./scripts/open-spec-pr.sh:20)
WARN Comments: commented-out code (./scripts/check-security-hardening.sh:39)
WARN Comments: commented-out code (./scripts/judgment-preflight.sh:16)
WARN Comments: commented-out code (./scripts/check-model-env.sh:30)
WARN Comments: commented-out code (./scripts/gate-stats.sh:20)
WARN Comments: commented-out code (./scripts/check-pr-babysitter.sh:56)
WARN Comments: TODO/FIXME without an issue reference (./scripts/check-saga-tests.sh:85)
WARN Naming: boolean flag parameter (hasDedupStore) (./ci/templates/archunit/OutboxArchRules.java:197)
WARN Naming: boolean flag parameter (hasCompensation) (./ci/templates/archunit/SagaArchRules.java:147)
WARN Naming: boolean flag parameter (hasStateStore) (./ci/templates/archunit/SagaArchRules.java:201)
WARN Naming: more than three parameters (Fprintf) (./ci/templates/go-saga-lint.go:61)
WARN Naming: more than three parameters (synthesise_silent) (./scripts/voice/tts-worker.py:66)
WARN Naming: more than three parameters (run_engine) (./scripts/voice/tts-worker.py:87)
WARN Naming: more than three parameters (synthesise_silent) (./scripts/voice/tts-worker.py:90)
WARN Naming: more than three parameters (run_engine) (./scripts/voice/tts-worker.py:120)
WARN Naming: more than three parameters (handle_line) (./scripts/voice/tts-worker.py:126)
WARN Naming: more than three parameters (handle_line) (./scripts/voice/tts-worker.py:154)
WARN Null-discipline: return null (./ci/templates/eslint-saga-rules/saga-compensation.js:65)
✔ Design-principles check: 0 FAIL(s), 74 WARN(s).

## Evidence: scenario-to-behavior spot check

command: manual spot check of AC-051-01..AC-051-23 against scripts/tests/ac-051-goal-driven-development.bats and the implementation files they assert
exit: 0
at: 2026-12-18T11:43:16Z

Spot check passed: ADR/index, goal-contract doc, templates, builder loop/report/permissions, goal-contract gate no-op/validation/fences/fail-closed, build-driver wiring, worked example/pilot runbook/source row, and archive goal evidence assertions match the Given/When/Then scenarios.

No unaccounted behavior found in the diff.

# Post-PR CI check — round 1 (phase 2)

- **Round**: 1 of max 3 (phase-2 counter independent of phase 1)
- **PR**: https://github.com/RexiAI/my-engineering-standards/pull/140 (draft, OPEN, 1 commit)
- **Head under test**: `6c3b78d5d4c4a64ba6b04a20d384392822fd08af`
- **Round verdict**: not green — three checks terminal, all failing (no code fix applied)
- **Observed**: 2026-12-18T12:16:31Z → 2026-12-18T12:17:04Z

Status query (`bucket` is the PASS/FAIL parse rule):

command: gh pr checks 140 --repo RexiAI/my-engineering-standards --json name,state,bucket,workflow,link
exit: 0
at: 2026-12-18T12:26:04Z

```
[{"bucket":"fail","link":"https://github.com/RexiAI/my-engineering-standards/actions/runs/50293407832/job/155128987606","name":"Validate","state":"FAILURE","workflow":"Self CI"},{"bucket":"fail","link":"https://github.com/RexiAI/my-engineering-standards/actions/runs/50293407982/job/155128989216","name":"Review PR / Review PR","state":"FAILURE","workflow":"PR Review Agent"},{"bucket":"fail","link":"https://github.com/RexiAI/my-engineering-standards/actions/runs/50293400297/job/155128963124","name":"Validate","state":"FAILURE","workflow":"Self CI"}]
```

Failing check IDs (`conclusion == "failure"` on head `6c3b78d`):

command: gh api repos/RexiAI/my-engineering-standards/commits/6c3b78d5d4c4a64ba6b04a20d384392822fd08af/check-runs --jq '.check_runs[] | "\(.id)\t\(.name)\t\(.conclusion)"'
exit: 0
at: 2026-12-18T12:26:05Z

```
155128989216	Review PR / Review PR	failure
155128987606	Validate	failure
155128963124	Validate	failure
```

## Check 1 — `Review PR / Review PR` (run 50293407982) — environmental credential failure

Failure excerpt (`gh run view 50293407982 --log-failed`, verbatim):

```
level=ERROR message="stream error" providerID=deepseek modelID=deepseek-v4-pro ... error.error="AI_APICallError: Authentication Fails (governor) (request_id: 7259794e-5eb3-4da2-a2df-478153239da1)"
level=ERROR message="stream error" providerID=deepseek modelID=deepseek-v4-pro ... error.error="AI_APICallError: Authentication Fails (governor) (request_id: 37a7e9c3-e266-4472-a731-dced30654345)"
Error: Authentication Fails (governor) (request_id: 37a7e9c3-e266-4472-a731-dced30654345)
##[error]Process completed with exit code 1.
```

The review agent never reached the diff: the provider rejected the credential
(`Authentication Fails (governor)`), the same signature spec 044/045 recorded. It is
**not** a code or design failure and no builder fix applies; it is an environment/credential
condition on the review provider and is not counted as green. No `Review-Verdict:` comment
was produced for this head.

## Checks 2 and 3 — `Validate` (Self CI runs 50293407832 / 50293400297) — archive-ordering gate

Both runs fail only at the same step (`Check finished specs are archived`). Per-run step
census: 19 green, 1 failed, 21 skipped. Failure excerpt (`gh run view 50293407832 --log-failed`,
verbatim):

```
Check finished specs are archived
  [FAIL] 051-goal-driven-development is finished (has 30-report.md) but not archived — missing docs/changes/051-goal-driven-development.md
         Run: scripts/archive-spec.sh 051-goal-driven-development (stage 5d does this automatically)
1 finished spec(s) not archived!
##[error]Process completed with exit code 1.
```

This is the documented stage-ordering bootstrap (same as spec 044/045): `30-report.md`
already exists at stage 5b, while the archive that satisfies `check-specs-archived.sh` is
stage 5d's act, and 5d runs only after stage 5c writes `40-deploy.md`. The repo is a
non-frontend lane, so 5c records `Verdict: SKIPPED` and 5d archives; it is not a defect in
this spec's code and cannot be remediated before stage 5c/5d. The same ordering conflict
means phase 2 cannot go green before stage 5d; flagged for the pipeline/human, not worked
around by touching `check-specs-archived.sh` or archiving mid-loop (which would break the
stage-5c/5d preconditions).

## Fix routing (round 1)

1. **Self CI archive gate** → orchestrator/stage-5d act: run stage 5c (records the
   non-frontend skip) then stage 5d (`scripts/archive-spec.sh 051-goal-driven-development`).
   If phase 2 must be green before stage 3, that ordering conflict is a pipeline-design
   question for the human, not a code change in this PR.
2. **Review PR agent** → environment: provider credential rejected
   (`Authentication Fails (governor)`). Credential rotation/configuration, not code.

Phase-2 round 1 of max 3 is consumed. No production code was changed in this round.

## Local suite re-check (clean environment)

The inherited `SPEC_FIX_*` env leaked into the driver tests' child stubs, so the suite was
re-run with those variables cleared; the failing test `AC-049-14` passes in isolation and
in the full suite.

command: env -u SPEC_FIX_PHASE -u SPEC_FIX_ROUND -u SPEC_FAILING_GATES -u SPEC_FIX_EVIDENCE scripts/agent-test-summary.sh --run /tmp/opencode/full-test-phase2.log -- bats scripts/tests
exit: 0
at: 2026-12-18T12:32:52Z

```
SUMMARY: mode=run exit=0 signal=0 log_lines=1430 log=/tmp/opencode/full-test-phase2.log
1429 ok, 0 not ok
```

Targeted driver suite (same env clearing): `bats scripts/tests/run-spec-build.bats` — 8/8 ok, exit 0.
`scripts/check-audit-trail.sh 051-goal-driven-development` — exit 0.
`scripts/check-goal-contract.sh 051-goal-driven-development` — exit 0.

# Post-PR CI check — round 3 (phase 2)

- **Round**: 3 of max 3 (phase-2 counter independent of phase 1)
- **PR**: https://github.com/RexiAI/my-engineering-standards/pull/140 (draft)
- **Head under test**: `cebc21bc9937175b20c505f2e45c26d185374f62`
- **Round verdict**: not green — no code remediation applies; phase 2 budget exhausted (3/3)
- **Observed**: 2026-12-18T12:41:43Z → 2026-12-18T12:41:48Z

Status query (`bucket` is the PASS/FAIL parse rule):

command: gh pr checks 140 --repo RexiAI/my-engineering-standards --json name,state,bucket,workflow,link
exit: 0
at: 2026-12-18T12:41:48Z

```
[{"bucket":"fail","link":"https://github.com/RexiAI/my-engineering-standards/actions/runs/50296087060/job/155138071695","name":"Validate","state":"FAILURE","workflow":"Self CI"},{"bucket":"fail","link":"https://github.com/RexiAI/my-engineering-standards/actions/runs/50296086815/job/155138070773","name":"Review PR / Review PR","state":"FAILURE","workflow":"PR Review Agent"},{"bucket":"fail","link":"https://github.com/RexiAI/my-engineering-standards/actions/runs/50296077851/job/155138041385","name":"Validate","state":"FAILURE","workflow":"Self CI"}]
```

Failing check IDs (`conclusion == "failure"` on head `cebc21b`):

command: gh api repos/RexiAI/my-engineering-standards/commits/cebc21bc9937175b20c505f2e45c26d185374f62/check-runs --jq '.check_runs[] | "\(.id)\t\(.name)\t\(.conclusion)"'
exit: 0
at: 2026-12-18T12:41:48Z

```
155138071695	Validate	failure
155138070773	Review PR / Review PR	failure
155138041385	Validate	failure
```

## Check 1 — `Review PR / Review PR` (run 50296086815) — credential/provider failure

Failure excerpt (`gh run view 50296086815 --log-failed`, verbatim):

```
timestamp=2026-12-18T12:33:25.711Z level=ERROR run=0b4aa726 message="stream error" providerID=deepseek modelID=deepseek-v4-pro session.id=ses_d76db6fa4ffem9MAnyOH9GbjOs small=true agent=title mode=primary error.error="AI_APICallError: Authentication Fails (governor) (request_id: b6be91ff-203a-4333-bcee-66167e9b052d)"
timestamp=2026-12-18T12:33:26.180Z level=ERROR run=0b4aa726 message="stream error" providerID=deepseek modelID=deepseek-v4-pro session.id=ses_d76db6fa4ffem9MAnyOH9GbjOs small=false agent=build mode=primary error.error="AI_APICallError: Authentication Fails (governor) (request_id: 0954934f-fb81-4bab-882e-ef5ecce2abda)"
##[error]Process completed with exit code 1.
```

The review agent never reached the diff: the provider rejected the credential
(`Authentication Fails (governor)`). The self-hosted trigger
`.github/workflows/pr-review.yml` pins the shared workflow at
`21046d96796467f8238d6d613ce3a552bf3fced0`, whose provider-error guard predates
the `authentication` skip pattern that the current shared `ci-pr-review.yml`
carries; bumping that SHA (and wiring `DEEPSEEK_API_KEY`) is explicitly the
deferred pin-bump follow-up asserted by `scripts/check-pr-review.sh`
(AC-024-03-03/04/07), outside spec 051's surface and off-limits to the builder
as a gate edit. Credential rotation/configuration is an environment action, not
a code change in this PR. No `Review-Verdict:` comment was produced for this head.

## Checks 2 and 3 — `Validate` (Self CI runs 50296087060 / 50296077851) — archive-ordering gate

Both runs fail only at the same step (`Check finished specs are archived`).
Failure excerpt (`gh run view 50296087060 --log-failed`, verbatim):

```
  [FAIL] 051-goal-driven-development is finished (has 30-report.md) but not archived — missing docs/changes/051-goal-driven-development.md
1 finished spec(s) not archived!
##[error]Process completed with exit code 1.
```

This is the documented stage-ordering bootstrap: `30-report.md` exists at stage
5b, while `docs/changes/051-goal-driven-development.md` is written by stage 5d,
which runs only after stage 5c. It cannot be remediated before stage 5c/5d, and
the builder must not edit `scripts/archive-spec.sh` or create the archive
mid-loop.

## Local suite re-check (clean environment)

The driver's `SPEC_FIX_*` env was cleared so it does not leak into child stubs.

command: env -u SPEC_FIX_PHASE -u SPEC_FIX_ROUND -u SPEC_FAILING_GATES -u SPEC_FIX_EVIDENCE scripts/agent-test-summary.sh --run /tmp/opencode/full-test-phase2-round3.log -- bats scripts/tests
exit: 0
at: 2026-12-18T12:48:25Z

```
SUMMARY: mode=run exit=0 signal=0 log_lines=1430 log=/tmp/opencode/full-test-phase2-round3.log
```

Local gates re-checked:

command: bash scripts/check-scenario-traceability.sh --spec 051-goal-driven-development
exit: 0
at: 2026-12-18T12:41:49Z

```
Scenario IDs found: 23 live, 758 archived
✔ Scenario traceability check: every scenario traced, every reference resolves.
```

command: bash scripts/check-goal-contract.sh 051-goal-driven-development
exit: 0
at: 2026-12-18T12:41:49Z

```
No goal contract to check for 051-goal-driven-development (specs/051-goal-driven-development/12-goal.md not found).
```

command: bash scripts/check-audit-trail.sh 051-goal-driven-development
exit: 0
at: 2026-12-18T12:48:30Z

```
✔ Audit-trail check: specs/051-goal-driven-development complete, verifier evidence recorded.
```

command: bash scripts/check-code-principles.sh
exit: 0
at: 2026-12-18T12:48:30Z

```
✔ Design-principles check: 0 FAIL(s), 74 WARN(s).
```

command: bash scripts/check-no-hardcoded-secrets.sh
exit: 0
at: 2026-12-18T12:41:49Z

```
PASS check-no-hardcoded-secrets: no hardcoded credential values in agents, commands, scripts, docs, .github, config, templates, ci, skills, language-specific.
```

## Fix routing (round 3 — budget exhausted)

1. **Review PR agent** → environment/credential (`Authentication Fails
   (governor)`) plus the deferred pinned-workflow bump (`21046d9` →
   auth-skip revision + `DEEPSEEK_API_KEY` wiring), asserted by
   `scripts/check-pr-review.sh` and not a spec-051 code fix.
2. **Self CI archive gate** → stage 5c/5d act (`scripts/archive-spec.sh` owns
   the missing `docs/changes/051-goal-driven-development.md`).

Phase-2 round 3 of max 3 is consumed. No production code was changed in this
round. Failing check IDs for escalation: `155138070773` (`Review PR / Review
PR`), `155138071695` and `155138041385` (`Validate`).

## Quality gates

# Build Report — 051-goal-driven-development

## Summary
Implemented all 7 tasks of `051-goal-driven-development`:
1. Added `docs/adr/0036-goal-driven-pipeline-mode.md` and indexed it in `docs/adr/README.md`.
2. Added `docs/spec-pipeline/goal-contract.md`; updated `docs/SPEC_PIPELINE.md`, `docs/spec-pipeline/specifier.md`, and `agents/spec-specifier.md` with the command-test emission rule and six required sections.
3. Added `templates/GOAL.md` and executable `templates/goal-verify.sh` (fences → guards → primary metric; `GOAL MET`/`NOT YET`).
4. Updated `docs/spec-pipeline/builder.md` and `docs/spec-pipeline/audit-contract.md` with the bounded goal loop, attempt records, never-edit rule, and `## Goal` report evidence; updated `agents/spec-builder.md` and `opencode.json` permissions.
5. Added executable `scripts/check-goal-contract.sh` and wired gate id `goal-contract` into `scripts/run-spec-build.sh`, `commands/build.md`, `agents/spec-builder.md`, `docs/spec-pipeline/builder.md`, and `scripts/tests/run-spec-build.bats`.
6. Added the worked endpoint-p95 `cuadra-erp` example and pilot runbook to `docs/spec-pipeline/goal-contract.md`, and recorded the practitioner source in `docs/OFFICIAL_REFERENCES.md`.
7. Extended `scripts/archive-spec.sh` to embed goal contract content and a `## Goal attempts` summary; covered goal-driven and non-goal archive output in `scripts/tests/ac-051-goal-driven-development.bats`.
8. Phase 1 remediation (attempt 1): fixed the failing `tests` gate (5 stale cases in `scripts/tests/ac-041-agent-wiring.bats` targeted the retired `docs/spec-pipeline/verifier.md`) by restoring the canonical test-log capture contract and append recipe in `docs/spec-pipeline/builder.md` and re-pointing those assertions (plus stale stage-doc pointers) at that surviving carrier.

## Complexity & Structure Summary
- New shell scripts (`scripts/check-goal-contract.sh`, `templates/goal-verify.sh`) are decomposed into small single-responsibility functions with linear control flow.
- `scripts/check-code-principles.sh` exits 0 with 0 FAILs and 74 pre-existing WARNs; property tests skipped at `mvp` tier.
- `agents/spec-builder.md` is 80 lines and `agents/spec-specifier.md` is 97 lines, both under the 120-line cap.

## Gate Results

### `tests` — resolved test command (`SPEC_TEST_CMD` override)
- command: `scripts/agent-test-summary.sh --run /tmp/opencode/full-test-2.log -- bats scripts/tests`
- exit: `0`
- at: `2026-12-18T12:09:17Z`
- result: PASS (1429 ok, 0 not ok, 0 signal lines)

### `traceability` — `scripts/check-scenario-traceability.sh`
- command: `bash scripts/check-scenario-traceability.sh --spec 051-goal-driven-development`
- exit: `0`
- at: `2026-12-18T11:43:16Z`
- result: PASS (23/23 live scenarios `AC-051-01`..`AC-051-23` traced, every reference resolves)

### `complexity-and-principles` — `scripts/check-code-principles.sh`
- command: `bash scripts/check-code-principles.sh`
- exit: `0`
- at: `2026-12-18T11:39:59Z`
- result: PASS (0 FAIL(s), 74 pre-existing WARNs)

### `secrets` — `scripts/check-no-hardcoded-secrets.sh`
- command: `bash scripts/check-no-hardcoded-secrets.sh`
- exit: `0`
- at: `2026-12-18T11:39:59Z`
- result: PASS (no hardcoded credential values)

### `goal-contract` — `scripts/check-goal-contract.sh`
- command: `bash scripts/check-goal-contract.sh 051-goal-driven-development`
- exit: `0`
- at: `2026-12-18T11:39:59Z`
- result: PASS (no goal contract to check — `12-goal.md` absent; gate is a no-op without a goal contract)

### `audit-trail` — `scripts/check-audit-trail.sh`
- command: `bash scripts/check-audit-trail.sh 051-goal-driven-development`
- exit: `0`
- at: `2026-12-18T11:43:29Z`
- result: PASS (folder complete, all five verifier evidence blocks recorded)

### `mutation` — `scripts/run-mutation.sh`
- Stage 5a (`scripts/run-mutation.sh --evidence`) appends the `## Mutation testing` block; not produced by the builder.

## Final Test Status
- New spec 051 acceptance + unit suite (`scripts/tests/ac-051-goal-driven-development.bats`): **24 tests, 0 failures** (`exit: 0`).
- Full bats suite (`scripts/agent-test-summary.sh --run /tmp/opencode/full-test-2.log -- bats scripts/tests`): **1429 ok, 0 not ok**, `exit: 0`, 0 signal lines.
- Updated existing suites: `scripts/tests/run-spec-build.bats` (stubs/asserts `goal-contract` gate; 8 tests pass), `scripts/tests/archive-spec.bats` (5 tests pass), `scripts/tests/ac-041-agent-wiring.bats` (re-pointed to `docs/spec-pipeline/builder.md`; 6 tests pass).
- Core gates: `check-orchestration.sh`, `check-model-env.sh`, `check-antigravity.sh`, `check-agent-line-cap.sh`, `check-skills.sh`, `check-doc-section-refs.sh`, `check-governance.sh`, `check-stop-and-ask-matrix.sh`, `check-remediation-budget.sh`, `check-post-pr-ci-loop.sh`, `check-agent-loading.sh`, `check-agent-evals.sh`, `check-code-principles.sh`, `check-no-hardcoded-secrets.sh`, `check-gate-consistency.sh`, `measure-stage-read-cost.sh`, `check-bats-assertions.sh` — all exit `0`.

Remediation record: Phase 1, attempt 1 (`tests` gate — 5 failing cases in `scripts/tests/ac-041-agent-wiring.bats` read the retired `docs/spec-pipeline/verifier.md`; restored the canonical test-log capture section and append recipe in `docs/spec-pipeline/builder.md`, re-pointed the assertions and stale stage-doc pointers to that surviving carrier; full `bats scripts/tests` exits 0 with 1429 ok, 0 not ok). Phase 2, round 1: no code remediation applied — Self CI fails only on the documented stage-ordering archive gate (`check-specs-archived.sh` wants `docs/changes/051-goal-driven-development.md`, which stage 5d writes after stage 5c), and `Review PR / Review PR` fails on provider credentials (`Authentication Fails (governor)`); evidence recorded in `25-verification.md` §Post-PR CI check — round 1 (phase 2). Phase 2, round 3: no code remediation applied — phase-2 budget exhausted (3/3) on the same non-code causes (provider credential rejection / deferred pinned-workflow bump asserted by `scripts/check-pr-review.sh`, and the stage-5d archive-ordering gate); local suite re-checked green (`bats scripts/tests`, exit 0, 0 signal lines) and evidence recorded in `25-verification.md` §Post-PR CI check — round 3 (phase 2); failing check IDs escalated: 155138070773 (`Review PR / Review PR`), 155138071695 and 155138041385 (`Validate`).

## Final Audit Resolution (`32-final-audit.md`)
- **Incomplete**: none — all 7 tasks are implemented and traced.
- **Assumed without checking**: the `cuadra-erp` endpoint-p95 figures/dataset path are illustrative because no `cuadra-erp` checkout exists in this workspace; template scripts were exercised in temporary repos; `templates/opencode.json.bridge` mirrors the new deny rules without a child-repo bootstrap run.
- **Not exercised**: a live builder session against a real `12-goal.md`, live GitHub PR creation/push, and fetching the practitioner article URL (the Builder never pushes and the source is cited, not re-measured).

## Mutation testing

command: /home/dbueno/.local/share/opencode/worktree/471827/spec-051/scripts/run-mutation.sh --tier mvp --risk standard --evidence specs/051-goal-driven-development/30-report.md
exit: 0
at: 2026-12-18T12:16:27Z
score_covered: n/a
score_including_no_coverage: n/a
threshold: 80
verdict: SKIP
reason: skipped (tier: mvp)

## 32-final-audit.md

# Final Audit — 051-goal-driven-development

## Incomplete
- None. All 7 tasks in `10-tasks.md` are implemented and covered by the 23 acceptance scenarios (`AC-051-01`..`AC-051-23`) plus unit tests.

## Assumed without checking
- The worked endpoint-p95 example uses an illustrative baseline/mock dataset path for `cuadra-erp`; no `cuadra-erp` repository is available in this workspace, so the metric figures are not measured here.
- `templates/GOAL.md` and `templates/goal-verify.sh` are exercises of the reusable template shapes; the verifier template is tested in temporary git repositories rather than against a consuming project.
- `templates/opencode.json.bridge` received the same new builder deny rules as `opencode.json` for child-repo parity; no child-repo bootstrap was run in this pass.

## Not exercised
- A live `opencode` session running the builder goal loop with a real `12-goal.md` is not exercised here (no measurable-goal spec exists in this repo; the procedure and gate are verified directly).
- Live GitHub PR creation/push/merge and the article URL fetch were not performed; the Builder never pushes, and the practitioner source is recorded as a citation rather than re-fetched.

## 40-deploy.md

# Deploy evidence

Deploy URL: none
Build status: skip
Health check: skip
E2E: skip
Verdict: SKIPPED
Reason: Non-frontend repo — deploy verification not applicable
Checked at: 2026-12-19T16:19:51Z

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

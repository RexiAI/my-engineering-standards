# 046 — One agent per task; split only when the model needs it

Status: informal spec (Part 1 of 2 — ADR, capability config, resolver, split
guard, risk profile). **Parts 1 and 2 ship in one PR**
(`spec/046-one-agent-per-task`); Part 2 lives in
`specs/047-retire-extra-pipeline-agents/` and calibration in
`specs/048-harness-calibration/`. Supersedes the
Spanish draft `spec-pipeline-adaptativo-mejorado.md` (kept locally, never
committed). Source of truth for the harness argument:
<https://claude.dev/blog/unhobbling-agent-harnesses/?via=dailydev> — Lance Martin,
"Unhobbling agent harnesses", claude.dev, 2026-12-08.

## Why this task exists

The pipeline runs one task — implement a reviewed spec — through four agents
(Coder → Refactorer → Verifier → Mutation Runner), plus a separate Deploy
Verifier, on every spec, regardless of model. That is agents stacked on agents:
the article's "redundant review of intermediate work" (+89% cost, no accuracy
gain) and "fixed specialist roles" (+55% mandatory delegation) anti-patterns, in
the same harness.

The article's actual recommendation is not "use more agents when the model is
weak". It is:

- give the goal, the reasons, and completion criteria;
- run checks on the **finished** work, not on intermediate steps;
- let one agent hold the task, and divide work only by the **context each part
  needs** — not by a role list copied from a process diagram;
- show real resource limits, and keep hard limits as backstops.

So the target is **one implementing agent per task**. A split is justified only
when the model cannot be held to the same completion criteria alone — today
that is the fast/flash class (the OpenCode roster), not the strong runtime tier
(Antigravity `pro`). Six to eight agents are not "more safety"; the gates are
the safety, and the agents are process.

## What the article establishes (primary source, verify locally)

Measured effects on the article's support-desk benchmark, Claude Opus 5.x:

| Anti-pattern | Reported effect | Where it lives here |
|---|---|---|
| Verification rituals | +23% cost, no gain | Stage prose asking for checks the scripts already run |
| Redundant intermediate review | +89% cost, no accuracy gain | Refactorer + Verifier + Mutation Runner on one implementation task |
| Reasoning scaffolds | Unnecessary; can cause refusal | Absent — keep it absent |
| Fixed process guidance | >80% of a system prompt removed with no eval loss | Prescriptive step lists where only gate order matters |
| Narrow tools | General tools win; keep narrow only for a boundary | Deterministic `scripts/*` gates are good; narrow *agents* are the excess |
| Mandatory delegation / fixed roles | +55% cost; one agent + skills often wins | The orchestrator's mandatory stage-by-stage delegation |
| Undersized token budget | 41% vs 100% late-shift resolution at 6k vs 40k | No budget is shown to stages |
| Hidden time/token limits | Cannot plan around an unseen limit | Retry bounds exist but are not surfaced |
| Boosters (IMPORTANT/MUST/CRITICAL) | +11% cost, uncalibrated | Nearly absent (4 matches); keep it that way |

**Vendor caveat.** Numbers are Claude-family measurements. Antigravity's tiers
and the OpenCode roster have their own goldilocks points. Use the *shape* of the
finding and measure locally with `evals/` (ADR 0022) + `runs.jsonl`; do not
transplant percentages.

## What already exists (do not rebuild)

- `lite`/`full` with tier guard, decision log, human override: `docs/SPEC_PIPELINE.md
  §Lite mode`, `docs/spec-pipeline/lite-mode.md`, `scripts/resolve-pipeline-mode.sh`,
  ADR 0020. Note: even `lite` keeps three agents (Coder → Verifier → PR Opener).
  The tier guard is kept and redefined (production/multi-service/undetectable →
  never solo); the token matcher and size classifier it used to sit beside are
  deleted, because the resolver owns the whole decision.
- Verifier rationale: `docs/spec-pipeline/rationale.md` (self-report is not
  evidence; information barrier). This survives — as a **scripted** check, and as
  an agent only in split mode.
- Stage model roster, no pins: ADR 0011, `docs/spec-pipeline/model-config.md`,
  `config/model.local.env.example`.
- Antigravity surface, model tiers, hooks: `docs/ANTIGRAVITY.md`, ADR 0030.
- Eval harness grading outcomes, never stage counts: `evals/`, ADR 0022.
- Bounded remediation (max 3 per phase), never-list, stop-and-ask: `docs/SPEC_PIPELINE.md`.
- Conformance tiers: `docs/CONFORMANCE_TIERS.md`.
- E2E already follows the principle ("agent only where steps cannot be
  pre-planned; everything else a script"): `agents/e2e-runner.md`.

The delta is: **one implementing agent per task by default; split to two only for
the fast model class; convert quality/verification/deploy stages from agents into
scripts and skills; stop using agent count as a risk control.**

## The rule: one agent per task

A *task* is a unit with its own inputs, completion criteria, and permissions.
A *spec* is not one task — formalizing it, building it, and publishing it are
three tasks at three different times with three different permission sets.
That is why "one agent" does not mean "one agent for the whole pipeline".

| Task | One actor | Not a role list |
|---|---|---|
| Formalize the informal spec | `spec-specifier` (loads a design skill when the surface is UI) | No separate UX agent unless the design is itself a task; no spec "team" |
| Review the formalized spec | **Human gate** (normal mode) | No agent reviews the specifier |
| Implement the reviewed spec | `spec-builder` (new; absorbs Coder + Refactorer) | No refactorer, no mutation agent, no per-step reviewer |
| Re-run the claims independently | **Scripts** + `scripts/check-audit-trail.sh`; `spec-verifier` agent **only in split mode** | Verification is not a permanent second implementer |
| Mutation evidence (tier-gated) | `scripts/run-mutation.sh`, evidence recorded | No `spec-mutation-runner` agent |
| Deploy verification | CI + `scripts/verify-deploy.sh`, evidence recorded | No `spec-deployer` agent |
| Open the draft PR | `spec-pr-opener` (T2 permission boundary) | Mechanical; this is a boundary, not reasoning |
| Archive the spec | Archive script, invoked after deploy evidence | No archival agent |

Net agent surface: **4 agents** (`spec-specifier`, `spec-builder`,
`spec-verifier` for split only, `spec-pr-opener`) instead of 8. The orchestrator
stays as a thin dispatcher; all mechanical sequencing moves into scripts.

Why the boundaries survive while the quality stages do not:

- **Information barrier** (builder must not read `00-informal.md`) is a
  context-partition rule — exactly the article's "divide by the context each part
  needs". It is enforced by the task boundary (spec task → build task), not by
  an extra agent.
- **T0 Verifier / T2 PR Opener** are permission boundaries. A model cannot grant
  itself T2, whatever its capability. Keep them.
- **Refactorer, Mutation Runner, Deployer** produce evidence, not permissions.
  A deterministic script produces the same evidence for a fraction of the cost.
  If the human reads a report, that is a gate, not an agent.

## When to split (the only model-dependent decision)

Split means **exactly two** build-time agents: `spec-builder` and
`spec-verifier`. Never three. If a task seems to need a third, the task is
underspecified — fix the spec, not the team.

| Implementing-model class | Build shape | Why |
|---|---|---|
| `frontier` (e.g. Antigravity `pro`, an Opus-class seat) | **Solo** (every conformance tier — D2): builder runs to completion criteria; scripts re-run and record every gate; PR Opener opens | The model can hold the task and self-check; a second agent is the anti-pattern the article measured. Extra safety on `production`/`multi-service` comes from the tier's gates + human review, not the cast |
| `standard` / `small` (fast/flash class; today's OpenCode roster) | **Split**: builder + independent verifier (fresh context, independent re-run + spot-check) | The model is less reliable at self-checking and at holding the whole completion contract; here the second context buys something measurable |
| Unknown / undeclared class | **Split**, recorded as `strength=unverified` — an unknown class is never asserted equal to another | Conservative: never assume the stronger class; one extra check is cheaper than a silent regression |
| High risk (auth, payments, PII, migrations, risk-path diff) | **Solo or split per class**, plus full human review and extra deterministic gates | More agents do not substitute for human reading; the article and this repo's own caution agree |

**Decision D2 (confirmed):** one implementing agent is enough for `production`
and `multi-service` when the declared class is `frontier`. This amends ADR
0020: the old tier-based `lite` refusal is replaced by capability-based
`single`/`split` selection plus tier-gated deterministic checks (including
mutation on `production`/`multi-service`/`unknown` or `risk=high`) and mandatory
human review on high risk.

Two hard conditions on split mode:

1. The verifier seat must be **at least as strong** as the implementer. A weak
   verifier is worse than none (`docs/spec-pipeline/model-config.md`). If no
   such seat is reachable, the run is solo + scripts (`reason=split-refused-weak-verifier`),
   not split with a weak checker.
2. Capability is **declared per machine/runtime**, never self-assessed by the
   agent. Same reasoning as lite mode: an agent asked "are you strong enough?"
   has an incentive to say yes. Abstract classes only in docs; the real mapping
   lives in a gitignored config with a committed example.

Today that maps to: Antigravity `pro` → solo; OpenCode fast/flash roster →
split; `flash_lite` → split; anything undeclared → split.

## Resolver rules

Keep `single`/`lite`/`full` as *labels* if compatibility matters, but redefine
them so none of them means "more agents":

- `single` = one implementing agent + scripts (frontier class, any tier).
- `lite` = builder + verifier (split class), scripts. Pinned alias → `split`.
- `full` = **deprecated as an agent chain.** High risk now selects extra gates +
  mandatory human review, at the same agent count. Pinned alias → `split`. Keep
  the name only for the risk/evidence profile, not for a longer cast.

Ordered rules, first match wins:

1. Explicit flag → that profile, recorded as an override (`override=explicit`
   and `human_review=required` when forcing `single` on a `standard`/`small`
   class); high risk still forces full human review, and a solo override is
   never silent.
2. High risk → human-review profile + risk gates (agent count unchanged).
3. Unknown/undeclared class → split (`strength=unverified`).
4. `standard`/`small` → split.
5. `frontier` → single.
6. Any spec that would need a third agent → stop and fix the spec (ambiguity
   path), do not assemble a bigger team.

Escalation never adds agents:

- Same gate fails twice for the same cause (within max-3) → if solo, switch to
  split once; if already split, stop and escalate to the human.
- Diff touches an unanticipated risk path → risk gates + full human review.
- Blocking ambiguity → human gate.
- Never downgrade automatically; never add a third agent; never let the agent
  decide.

## Contract for `spec-builder` (the one implementing agent)

Absorbs Coder and Refactorer duties as **completion criteria**, not as a stage
handoff.

- Inputs: `10-tasks.md`, `20-acceptance/`, `15-design.md` if present, all guides,
  and the gate scripts. Must not read `00-informal.md`. (The visible budget signal
  is deferred to 048 — see §Resource signals and unattended runs; the builder
  reads no budget value this spec does not produce.)
- Deliverables: code + tests; every gate green with script-recorded evidence;
  `25-verification.md` and `30-report.md` in the standard format; decisions in
  `45-decisions.md`; a final audit.
- Structure duty lives here: complexity/CRAP/duplication/property-test gates are
  part of done, not a follow-up pass by another agent.
- Forbidden: editing `20-acceptance/` or gate config to pass; declaring a gate
  green without its script output; opening the PR; spawning helper agents.
- Evidence comes from `scripts/record-gate-run.sh` output, not from the builder's
  prose. A rule that exists only in a prompt is a request, not a guarantee.
- Final audit, written before fixing anything: what is incomplete, what was
  assumed without checking, what was not exercised. Resolve or justify each in
  the report. The file survives context compaction.
- Stop conditions: blocking ambiguity → human gate; same gate twice → one
  escalation (solo → split) or stop; risk path → risk gates + human review.

## What gets deleted or converted

| Today | After | Reason |
|---|---|---|
| `agents/spec-coder.md` + `agents/spec-refactorer.md` | `agents/spec-builder.md` | One implementation task, one agent; structure is a completion criterion |
| `agents/spec-mutation-runner.md` | `scripts/run-mutation.sh` + evidence | Tier-gated evidence, not reasoning; no agent needed |
| `agents/spec-deployer.md` | CI + `scripts/verify-deploy.sh` + evidence | Mechanical wait/verify |
| `agents/spec-ux.md` | Design skill loaded by the specifier (agent only when design is its own task) | Same context as formalization for normal surfaces |
| `agents/spec-verifier.md` | Scripts always; agent only in split | Independence of *evidence* is scripted; independent *judgment* only where the model needs it |
| 8-stage orchestration | Thin dispatcher + scripts for sequencing/archiving | Predictable steps belong in code |

Gates are untouched: same scripts, same thresholds, same audit trail. Only the
cast shrinks.

## Resource signals and unattended runs

- Show each stage the real remaining token/time budget and whether to finish fast
  or use it; size it to the task; hard caps as backstops. Never show a cap so
  small the model stops early (article: 41% vs 100%).
  **Deferred, not delivered here.** No producer exists today: nothing in the
  pipeline writes a token-spend value, so a signal would display a number nothing
  measures. The prerequisite is recorded in
  `specs/048-harness-calibration/00-informal.md` §Token/time telemetry
  prerequisite, and neither 046 nor 047 carries a budget-signal task.
- Add a harness-issue path for `/autopilot`: a script appends environment/task
  problems (missing file, broken credential, tool failing silently) to a per-spec
  report — `35-harness-issues.md` — that the morning report links, with
  secret-shaped details redacted. Never a gate failure, never a fake green.
- Token telemetry: measure in evals first; a `runs.jsonl` schema change needs its
  own ADR (ADR 0027). Owned by 048 with the producer work above.

## Validation and calibration

Calibration is **not** part of 046 or 047. It lives in
`specs/048-harness-calibration/00-informal.md`, because it needs archived specs,
paired solo/split runs, and 2–4 weeks of post-merge defects — evidence this
refactor cannot produce while it lands. 046/047 ship `unknown` capability and a
conservative split default; 048 measures the boundary and changes the value only
after a recorded verdict.

The experiment design is still the one below; it is now owned by 048.

Use `evals/` (ADR 0022) + `runs.jsonl`; do not hand-roll a benchmark.

- Sample: 10–15 archived specs (`docs/changes/NNN-*`), low/medium/high complexity.
  High-risk specs only confirm that human review is forced.
- Design: same spec, same model, solo vs split; grade outcomes only (never stage
  counts); record cost.
- Metrics: tokens, wall time, gates green first try, retries, escalations,
  mutation score, PR review changes, post-merge defects (2–4 weeks).
- Pre-registered success: quality not below the current chain; a meaningful
  token/time saving; escalation rate low enough to show the class boundary is
  right.
- Calibrate the class boundary (the solo/split line) per runtime; re-run whenever
  the model changes.

## Scope (files likely touched)

- Delete/merge agents above; add `agents/spec-builder.md`; keep `spec-pr-opener`.
- `docs/SPEC_PIPELINE.md`, `docs/spec-pipeline/{lite-mode,harness-modes}.md`.
- `scripts/resolve-pipeline-mode.sh` (single owner; `single`/`split` profiles) +
  bats table tests; committed capability config example + gitignored real file.
- `commands/{spec,build}.md`, `.agents/skills/{spec,build,autopilot}/SKILL.md`.
- Deploy verification and archiving as scripts; autopilot issue reporting.
- ADR required: pipeline roles change (`docs/GOVERNANCE.md §ADR Requirement`).

## Draft acceptance criteria

- AC-046-01: one implementing agent per task; the resolver cannot select a
  third build agent, ever; `frontier` resolves to `single` on every conformance
  tier (D2).
- AC-046-02: `frontier` resolves to one agent + scripts; `standard`/`small` and
  unknown resolve to two; the decision is logged with the class and reason.
- AC-046-03: split is refused when the verifier seat is weaker than the
  implementer, falling back to `single` + scripts.
- AC-046-04: high risk adds gates + mandatory human review and never adds agents.
- AC-046-05: every gate runs in every profile, with script-recorded evidence;
  the builder cannot edit `20-acceptance/`, gate config, or any gate/evidence
  script, and `check-audit-trail.sh` must exit 0 before it reports done (owned by
  Part 2, `specs/047-retire-extra-pipeline-agents/`).
- AC-046-06: only `spec-pr-opener` pushes and opens the draft PR (Part 2).
- AC-046-07: mutation, deploy verification, and archiving run without dedicated
  agents and produce the same evidence artifacts (Part 2).
- AC-046-08: no general doc gains a model or provider id; `check-agent-models.sh`
  stays green.
- AC-046-09: unattended runs record harness issues in a deterministic
  `35-harness-issues.md` report, secret-shaped details redacted, linked from the
  morning report (Part 2).
- AC-046-10: the calibration experiment reports cost and quality for solo vs
  split against the current chain before defaults change — **moved to spec 048**
  (`specs/048-harness-calibration/00-informal.md`); 046 and 047 do not deliver it.

## Open decisions

| # | Decision | Recommendation |
|---|---|---|
| D1 | Keep `lite`/`full` names? | Keep as compatibility aliases; redefine them as agent-count profiles, never as "more agents for risk" |
| D2 | Is one agent enough for `production`/`multi-service`? | Yes; the extra safety is the tier's gates + human review, not the cast |
| D3 | Where does capability live? | Per-machine gitignored config with a committed example; Antigravity tiers map onto it; never in docs, never agent-decided |
| D4 | Unknown class default | Split (one extra check), never the old chain |
| D5 | Does the Verifier stay at all? | As scripts always; as an agent only in split, and only with a seat at least as strong as the implementer |
| D6 | Does UX stay an agent? | Only when design is its own task; otherwise a skill loaded by the specifier |
| D7 | Is `spec-pr-opener` an agent or a script? | Agent today because governance names it the sole T2 actor; revisit only with a governance ADR |
| D8 | Budget display format | Deferred to spec 048: real remaining budget in the stage prompt + hard caps, after 048 adds a spend producer; validate in evals |

## Non-goals

- No gate, threshold, or conformance-tier change.
- No model or provider ids in general docs.
- No change to the commit/push carve-out, never-list, or stop-and-ask matrix.
- No removal of the human gate in normal mode.
- No claim that the article's percentages transfer to another model family or
  runtime without local measurement.

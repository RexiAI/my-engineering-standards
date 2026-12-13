# 046-one-agent-per-task

> Spec pipeline archive. Original source: `specs/046-one-agent-per-task/` (deleted by this script).
> Archived: 2026-12-13

## Original ask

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

## Tasks

# 046 — One agent per task (Part 1: ADR, capability config, resolver, risk profile)

Derived from `specs/046-one-agent-per-task/00-informal.md`. Five tasks, ordered
so each task's verification command passes once its dependencies have landed and
the finished tree is green. Each task names the files it touches, the acceptance
file that carries its scenarios, and the command that proves it.

**Delivery.** 046 and 047 ship together on one branch and one PR
(`spec/046-one-agent-per-task`):
- **046 (this spec):** ADR, per-machine capability config, single-owner
  resolver (retiring `lite-trigger.sh` and `classify-spec-size.sh`), split
  strength guard, and language-agnostic risk detector (`--diff` + task scan).
- **047 (`specs/047-retire-extra-pipeline-agents/`):** `spec-builder`,
  retiring the five extra agents and updating gates/bats, scripted mutation and
  deploy evidence, design skill, thin dispatcher, prompt hygiene, harness issues,
  doc reconciliation, and OpenCode loadability.
- **048 (`specs/048-harness-calibration/`):** calibration experiment, separate.
A single PR is mandatory: this spec changes the resolver contract and removes
the old classifiers while 047 updates the commands and agent surfaces that read
them. Merging 046 alone would leave `main` with commands that call a contract
and scripts that no longer exist.
- **048 (`specs/048-harness-calibration/`):** Paired solo-vs-split calibration
  experiment and token/time telemetry prerequisite.

**Scope guard.** This spec changes no existing gate's threshold. Every existing
`scripts/check-*.sh` threshold, the complexity cap (≤6), the mutation threshold
(80), the conformance-tier table, the commit/push carve-out, the never-list, the
stop-and-ask matrix, and the human gate in normal mode stay byte-identical. No
general doc gains a model or provider id. No profile can select a third build
agent.

**No design artifact.** This spec has no frontend surface: it touches ADRs,
config, scripts, and docs. `15-design.md` is intentionally absent and Stage 1.5
does not run.

## Dependency graph

```
Task 1 (ADR)
  └─ Task 2 (capability config)
       └─ Task 3 (resolver + delete old classifiers)
            ├─ Task 4 (split guard)
            └─ Task 5 (risk profile)
```

**Scenario map.** Twenty-four scenarios total, sequential with zero gaps:

| Task | Acceptance file | Scenario ids |
|---|---|---|
| 1 | `20-acceptance/AC-046-adr.md` | AC-046-01 … AC-046-04 |
| 2 | `20-acceptance/AC-046-capability-config.md` | AC-046-05 … AC-046-09 |
| 3 | `20-acceptance/AC-046-resolver.md` | AC-046-10 … AC-046-16 |
| 4 | `20-acceptance/AC-046-split-guard.md` | AC-046-17 … AC-046-20 |
| 5 | `20-acceptance/AC-046-risk-profile.md` | AC-046-21 … AC-046-24 |

---

## Task 1 — Record the role change in an ADR

**Depends on:** none.
**Files:** `docs/adr/0032-one-agent-per-task.md` (new; use the next free number if
0031 is taken), `docs/adr/README.md`.
**Acceptance file:** `20-acceptance/AC-046-adr.md`.
**Verification:** `bash scripts/check-governance.sh` exits 0.

Why first: `docs/GOVERNANCE.md §ADR Requirement` makes an ADR review-blocking for
any change to pipeline roles. Redefining the resolver and planning the five-agent
retirement in spec 047 is exactly that class of change; landing the record first
gives both PRs one architectural anchor.

Acceptance criteria:

- The ADR is written from `templates/ADR.md` and carries `## Title`, `## Status`,
  `## Context`, `## Decision`, `### Alternatives Considered`, `## Consequences`,
  `## Compliance`, `## Notes` in that order; `## Status` is `Proposed`.
- The Decision section states all six load-bearing choices: the four-agent
  surface; one implementing agent per task by default; split for
  `standard`/`small`/unknown classes with a verifier at least as strong as the
  implementer when both classes are known (unknown pairs marked
  `strength=unverified`); capability declared per machine in gitignored config,
  never agent-self-assessed; mutation, deploy verification, and archiving
  converted to scripts with unchanged evidence artifacts; the dispatcher reduced
  to mechanical sequencing in scripts.
- The Decision section records Decision D2 and **amends ADR 0020**: `frontier`
  resolves to `single` on every conformance tier including `production` and
  `multi-service` — replacing ADR 0020's tier-based `lite` refusal with
  capability-based `single`/`split` selection plus tier-gated deterministic
  checks and mandatory human review on high risk.
- The alternatives table lists at least four rejected options, each with one pro
  and one con: keep the eight-stage chain; let the agent self-assess its class;
  add a third build agent for high risk; convert `spec-pr-opener` into a script.
- `## Consequences` records: no gate or threshold changed; no model or provider
  id added to a general doc; ADR 0020 (as amended by this ADR) and ADR 0028
  (bounded mutation) remain in force; the commit/push carve-out still names
  `spec-pr-opener` only; no agent can rewrite the gates — the builder's deny list
  covers every gate and evidence script, so evidence integrity is a boundary of
  the design.
- `docs/adr/README.md` gains exactly one row linking the new ADR with status
  `Proposed`; the row's number and link target resolve to the new file.

---

## Task 2 — Declare capability per machine in gitignored config

**Depends on:** Task 1.
**Files:** `config/capability.local.env.example` (new),
`config/capability.local.env` (gitignored, never committed), `.gitignore`,
`templates/.envrc.example`, `scripts/check-capability-env.sh` (new),
`scripts/guard-env.sh`, `scripts/tests/ac-046-capability.bats` (new).
**Acceptance file:** `20-acceptance/AC-046-capability-config.md`.
**Verification:** `bash scripts/check-capability-env.sh` exits 0;
`bash scripts/run-bats-parallel.sh scripts/tests/ac-046-capability.bats`.

The capability a run may assume is a property of the machine and runtime, not a
judgement the model makes about itself. An agent asked "are you strong enough to
work alone?" has an incentive to answer yes, so the answer must come from a file
the agent cannot author and the resolver reads.

Acceptance criteria:

- `config/capability.local.env.example` is committed and defines exactly the two
  keys `SPEC_IMPLEMENTER_CLASS` and `SPEC_VERIFIER_CLASS`, one occurrence each,
  with a value from the closed set `frontier`, `standard`, `small`, `unknown`.
  The committed default for both is `unknown`.
- The example contains no vendor, provider, or model id: no token from
  `deepseek`, `anthropic`, `openai`, `gemini`, `gpt-`, or `claude-`, and no
  assignment value contains `/`.
- `config/capability.local.env` is listed in `.gitignore`, satisfies
  `git check-ignore -q`, and is absent from `git ls-files`.
- `scripts/check-capability-env.sh` is executable, exits 0 clean, 1 on a finding,
  2 when a required tool or fixture is missing, and supports `--self-test`; it
  validates the key set, the closed value set, the ignore/tracking rules, and
  the no-vendor-token rule, and prints `FAIL AC-046-<NN> — <path>: <reason>` for
  each finding.
- `templates/.envrc.example` loads the example first and the gitignored real
  file second via `dotenv_if_exists`, so a per-machine override wins, exactly as
  the model roster already does.
- `scripts/guard-env.sh` adds `config/capability.local.env` to the files it
  guards: `git add -f config/capability.local.env` is refused in `--staged`
  mode, and a tracked capability file is refused in default mode, with the
  failure naming the path. The committed `.example` stays trackable.
- No file under `agents/`, `commands/`, or `.agents/skills/` reads
  `SPEC_IMPLEMENTER_CLASS` or `SPEC_VERIFIER_CLASS`; `scripts/resolve-pipeline-mode.sh`
  is the only consumer, and it never prompts for the value.

---

## Task 3 — Make the resolver the single owner of the profile decision

**Depends on:** Task 2.
**Files:** `scripts/resolve-pipeline-mode.sh` (rewritten),
`scripts/tests/resolve-pipeline-mode.bats` (rewritten table tests),
`docs/spec-pipeline/harness-modes.md` (new), `docs/spec-pipeline/lite-mode.md`,
`docs/SPEC_PIPELINE.md` (§Lite mode), `docs/ANTIGRAVITY.md` (its "lite vs full"
prose now points at the resolver instead of restating the class mapping),
`scripts/lite-trigger.sh` (deleted), `scripts/classify-spec-size.sh` (deleted),
`scripts/tests/ac-039-lite-mode.bats` (deleted; its table cases move into
`resolve-pipeline-mode.bats`), `scripts/tests/ac-039-lite-wiring.bats`
(rewritten to assert wiring against the resolver).
**Acceptance file:** `20-acceptance/AC-046-resolver.md`.
**Verification:** `bash scripts/run-bats-parallel.sh scripts/tests/resolve-pipeline-mode.bats scripts/tests/ac-039-lite-wiring.bats`.

One script decides `single` vs `split`, records the decision, and says how many
implementing agents the run may use. Nothing else re-implements the class or
size mapping, and the output domain is closed at one or two.

The old classifier pair is deleted, not aliased: `lite-trigger.sh` (a token
matcher) and `classify-spec-size.sh` (a spec-size heuristic) each carried a
mapping that the resolver now owns. Two thin aliases would leave two more places
where the decision could drift; both files go, their table tests move into the
resolver's own suite, and `docs/SPEC_PIPELINE.md`, `docs/spec-pipeline/lite-mode.md`,
and `docs/ANTIGRAVITY.md` name `scripts/resolve-pipeline-mode.sh` as the only
owner.

Acceptance criteria:

- The resolver prints six required key/value lines on stdout:
  `profile=<single|split>`, `implements=<1|2>`, `risk=<standard|high>`,
  `human_review=<required|optional>`, `strength=<verified|unverified>`, and
  `reason=<rule-id>`; it adds `required_gates=<comma-separated script names>`
  when `risk=high`. `implements` is `1` for `single` and `2` for `split`, on
  every fixture.
- The ordered rules, first match wins, are: (1) an explicit `--profile` flag,
  recorded as an override and never silent; (2) high risk adds gates and
  `human_review=required`, never agents, so rules 3-5 still decide the agent
  count; (3) unknown or undeclared class → `split` (`strength=unverified`);
  (4) `standard`/`small` → `split`; (5) `frontier` → `single` on every
  conformance tier including `production` and `multi-service` (D2); (6) a
  request for a third agent is refused, never resolved.
- `reason` names the matching rule id: `override`, `unknown-class`,
  `fast-class`, `frontier-class`, `split-refused-weak-verifier`. A high-risk
  run keeps the rule id that decided the profile and marks risk separately.
- An explicit `--profile single` on a `standard`/`small` class is honored only
  as an explicit override: the output carries `profile=single`, `implements=1`,
  `reason=override`, `human_review=required`, and the decision entry's `Why:`
  carries `override=explicit`; it can never be silent.
- With no capability config at all (unset variables), the resolver prints
  `profile=split`, `implements=2`, `strength=unverified`, and
  `reason=unknown-class`; it never assumes `frontier`.
- Every invocation appends exactly one six-line entry to
  `specs/NNN-slug/45-decisions.md` through `scripts/autopilot-decisions.sh`, with
  `Condition:`, `Options:`, `Chosen:`, `Why:`, `Reversibility:`, and `At:`, and
  `Why:` naming both the class read from config and the rule id.
- Any profile token outside `single` and `split` (for example `full-chain`,
  `triple`, `three`) exits 2 with a message on stderr, prints no profile line,
  and writes no decision entry.
- The legacy `lite` and `full` tokens remain accepted as aliases and are pinned
  in `docs/spec-pipeline/harness-modes.md`: `lite` → `split`, `full` → `split`,
  both `implements=2`. Neither token can select a third build agent, and no
  fixture resolves either token to `single`.
- `scripts/lite-trigger.sh` and `scripts/classify-spec-size.sh` do not exist; no
  file under `scripts/` other than `scripts/resolve-pipeline-mode.sh` and its
  bats suite carries a class→profile or size→profile table, and
  `docs/ANTIGRAVITY.md` no longer describes a `lite` vs `full` selection rule of
  its own.
- `frontier` appears as a class value only in the capability example, the
  resolver, the checker, and their tests; no agent, command, or harness skill
  file contains a class→profile mapping.

---

## Task 4 — Refuse split mode when the verifier is weaker

**Depends on:** Task 3.
**Files:** `scripts/resolve-pipeline-mode.sh`, `scripts/tests/resolve-pipeline-mode.bats`.
**Acceptance file:** `20-acceptance/AC-046-split-guard.md`.
**Verification:** `bash scripts/run-bats-parallel.sh scripts/tests/resolve-pipeline-mode.bats`.

A second context buys something only if the checker is at least as capable as the
implementer. A weak verifier is worse than none: it costs tokens and still
certifies a mistake.

Acceptance criteria:

- The class order is fixed and documented as
  `frontier (3) > standard (2) > small (1) > unknown (0)`.
- Split is permitted only when `rank(verifier) >= rank(implementer)` (for two
  known classes). When the check fails on any conformance tier, the resolver
  prints `profile=single`, `implements=1`, and
  `reason=split-refused-weak-verifier`, emits a warning naming both classes on
  stderr, and records `Chosen: single` with the refusal in `Why:`.
- Equal known ranks permit split (`strength=verified`): `standard`/`standard`
  and `small`/`small` both print `profile=split`.
- An unset or `unknown` verifier with a `small` or stronger implementer refuses
  split; an unset/`unknown` verifier with an unset/`unknown` implementer resolves
  to `profile=split` with `strength=unverified`, because neither class is known.
- The refusal applies to an explicit `--profile split` too: the flag cannot
  override the strength rule, and the run never prints `profile=split` with a
  weaker verifier.

---

## Task 5 — High risk adds gates and human review, never agents

**Depends on:** Task 3.
**Files:** `scripts/detect-risk-profile.sh` (new), `config/risk-paths.txt` (new),
`scripts/resolve-pipeline-mode.sh`, `scripts/tests/ac-046-risk.bats` (new).
Spec 047 wires the detector call into `commands/build.md`; this task owns the
detector and the `--diff` contract.
**Acceptance file:** `20-acceptance/AC-046-risk-profile.md`.
**Verification:** `bash scripts/run-bats-parallel.sh scripts/tests/ac-046-risk.bats`.

The old `full` profile bought "safety" with more agents. The replacement buys it
with deterministic gates and a human who reads the diff. Agent count is
unchanged by risk.

Acceptance criteria:

- `scripts/detect-risk-profile.sh <spec-dir>` prints exactly one line,
  `risk=standard` or `risk=high`, and a `reason=` line naming the trigger.
- `scripts/detect-risk-profile.sh --diff <base>` scans the real changed-file
  list, `git diff --name-only <base>...HEAD`, against `config/risk-paths.txt`;
  any match prints `risk=high` with `reason=diff:<path>`, no match prints
  `risk=standard`, and it never reads `10-tasks.md`. A base that does not resolve
  exits 2 and prints nothing.
- An exact `Risk: high` line in `10-tasks.md` sets `risk=high`.
- Otherwise, a file path named in `10-tasks.md` that matches a pattern in
  `config/risk-paths.txt` sets `risk=high`.
- The committed patterns are language-agnostic file-name shapes, not one
  language's directory convention; they cover at least `**/auth*`, `**/*Auth*`,
  `**/payments*`, `**/*Payment*`, `**/migrations/**`, `**/*Migration*`, and
  `**/pii*`, so `AuthService.java` and `internal/authz.go` both match without a
  per-language rule.
- No match prints `risk=standard`; a missing `10-tasks.md` exits 2 and prints
  nothing, so an unreadable input is never silently treated as low risk.
- The resolver's output for `risk=high` carries `human_review=required` and
  `required_gates=check-no-hardcoded-secrets.sh,check-code-principles.sh,check-scenario-traceability.sh,run-mutation.sh`;
  `implements` is unchanged from the class-derived profile (`frontier` stays 1,
  `standard` stays 2).
- No high-risk path in the resolver or the detector emits a third agent, a
  `verifier2`, or a stage count above two; the test asserts `implements` ≤ 2 for
  every risk fixture.

---

## Open questions

These are non-blocking: each carries a resolved default written into the tasks
above.

1. **Legacy alias mapping.** Resolved — Task 3 pins both aliases:
   `lite` → `split`, `full` → `split`, both `implements=2`. Neither token can
   regain a third agent. Spec 048 may move the class boundary; it does not change
   the alias set.
2. **Production solo policy (D2).** Resolved — `frontier` resolves to `single`
   on every conformance tier including `production` and `multi-service`. Extra
   safety on higher tiers comes from deterministic gates (including mutation) and
   human review, not from adding agents.
3. **Risk-path pattern file.** Committed `config/risk-paths.txt` using
   language-agnostic file-name shapes (`**/auth*`, `**/*Auth*`, …) so one rule
   covers Java, Go, and Node paths without editing a script.
4. **Capability file placement.** Separate `config/capability.local.env` (not
   mixed into `config/model.local.env`), guarded by `scripts/guard-env.sh`.
5. **Token/time telemetry.** Deferred to `specs/048-harness-calibration/00-informal.md`;
   no spend producer exists today.

## Acceptance scenarios

## AC-046-01 — The ADR follows the mandated template
## AC-046-02 — The Decision section states every load-bearing choice
## AC-046-03 — Rejected alternatives are recorded with a pro and a con
## AC-046-04 — Consequences name the unchanged constraints and the index row resolves
## AC-046-05 — The committed example defines exactly two keys with a closed value set
## AC-046-06 — The example carries no vendor or model id
## AC-046-07 — The real file is gitignored and the env loader overrides the example
## AC-046-08 — The checker validates the contract and fails closed
## AC-046-09 — No agent decides its own class
## AC-046-10 — The output contract fixes the agent count
## AC-046-11 — Unknown or undeclared class resolves to split
## AC-046-12 — Fast classes split and frontier stays solo across all tiers (D2)
## AC-046-13 — An explicit flag wins and is recorded as an override
## AC-046-14 — The decision is logged in the six-line format
## AC-046-15 — A third profile token is refused, never resolved
## AC-046-16 — Legacy tokens remain aliases inside the two-agent ceiling
## AC-046-17 — A weaker verifier refuses split and falls back to solo + scripts
## AC-046-18 — Equal ranks permit split and unknown classes are marked unverified
## AC-046-19 — An explicit split flag cannot override the strength rule
## AC-046-20 — An unset verifier cannot check a known implementer
## AC-046-21 — A declared high-risk spec keeps one agent and adds the risk gates
## AC-046-22 — High risk on a split class still uses two agents
## AC-046-23 — Risk is detected from declared paths and from the real diff
## AC-046-24 — Missing input is an error, never a low-risk guess

## Verification

# 25-verification.md — Specs 046/047

Verdict: PASS

## Evidence: scenario traceability

command: bash scripts/check-scenario-traceability.sh
exit: 0
at: 2026-12-13T18:26:56Z

Scenario traceability check: every scenario traced, every reference resolves.
Spec folders in scope: 046-one-agent-per-task, 047-retire-extra-pipeline-agents.

## Evidence: full test suite

command: bash scripts/run-bats-parallel.sh scripts/tests/*.bats
exit: 0
at: 2026-12-13T18:26:56Z

SUMMARY: 1153 ok, 0 not ok (TAP 1..1153).
full log: /tmp/opencode/final-bats.log (outside the spec folder, by contract).

## Evidence: complexity gate

command: bash scripts/check-code-principles.sh --gates complexity --json
exit: 0
at: 2026-12-13T18:26:56Z

{"tier":"mvp","fails":0,"warns":3}
The three warnings are pre-existing Go template findings (KISS_LINES), not in the
changed surface. Blocking gate passes.

## Evidence: design-principles gate

command: bash scripts/check-code-principles.sh
exit: 0
at: 2026-12-13T18:26:56Z

Design-principles check: 0 FAIL(s), 72 WARN(s).
WARNs are review hints; no FAIL blocks the pipeline.

## Evidence: scenario-to-behavior spot check

command: grep -n -A8 'AC-046-12' scripts/tests/resolve-pipeline-mode.bats; grep -n -A8 'AC-047-42' scripts/tests/ac-047-loadability.bats
exit: 0
at: 2026-12-13T18:26:56Z

Spot check passed: AC-046-12 asserts profile=split, implements=2 and
strength=verified for standard/standard, and frontier=single across tiers in
resolve-pipeline-mode.bats; AC-047-42 asserts the four config definitions carry
{a file prompt reference} and no tools list, and that the pinned-runtime probe
prints PASS for the four agents plus the tools-list-only negative fixture.
Assertions match the Given/When/Then text, not merely the test name.

## Finding: no unaccounted behavior

Diff skims as the cast/decision change the spec describes: ADR 0032/0033,
capability config, resolver, risk detector, builder, five agent retirements,
scripted evidence, dispatcher, docs, loadability. No production behavior outside
the spec is introduced.

## Quality gates

# 30-report.md — Specs 046/047

Pipeline mode: single (implements=1)
Implementing class: frontier
Verifier class: frontier
Verifier strength: verified
Risk: high (declared-path scan matched the spec's own auth/payments prose;
      human review required — no production auth/payment code changed)
Autopilot: false

## Gates

| Gate | Result | Evidence |
|---|---|---|
| Scenario traceability | PASS | 25-verification.md |
| Full test suite | PASS (1153 ok, 0 not ok) | 25-verification.md |
| Complexity | PASS | 25-verification.md |
| Design principles | PASS (0 FAIL, 72 pre-existing WARN) | 25-verification.md |
| Hardcoded secrets | PASS | check-no-hardcoded-secrets.sh |
| Agent loadability (structural) | PASS | check-agent-loading.sh |
| Agent loadability (pinned runtime 1.18.18) | PASS | check-agent-loading.sh --runtime /tmp/opencode-pin/opencode |
| Orchestration / governance / model env | PASS | check-* scripts |
| Read cost | PASS (max 0.498) | measure-stage-read-cost.sh |

## Mutation testing

Threshold unchanged at 80. The repository is conformance tier mvp and the
changed surface is shell, markdown, and config: no language mutation tool is
configured, so the mvp skip is recorded rather than faking a score.

## Final test status

PASS. No remediation rounds were needed after the two phase-2 fixes (vendor-token
self-match and read-cost regression).

## Mutation testing

command: scripts/run-mutation.sh --tier mvp --evidence specs/046-one-agent-per-task/30-report.md
exit: 0
at: 2026-12-13T18:27:03Z
score_covered: n/a
score_including_no_coverage: n/a
threshold: 80
verdict: SKIP
reason: skipped (tier: mvp)

## 32-final-audit.md

# 32-final-audit.md — Specs 046/047

## Incomplete

None known in the built surface.

## Assumed without checking

- The pinned OpenCode runtime probe (1.18.18) passes locally; CI must run it in
  the job that installs the pin.
- Antigravity interactive loading was validated structurally only; no `agy`
  session was run.
- Child repos consuming `.standards` were not bootstrapped or tested.

## Not exercised

- `production` and `multi-service` conformance tiers (this repo is mvp).
- Split profile on a real task (the build ran single; split is covered by tests).
- Live deploy verification against a real Vercel preview (non-frontend repo).
- `/autopilot` end-to-end queue operation.

Each item is either outside this repo's tier, verified by the tests cited in
25-verification.md, or recorded here for the reviewer rather than silently
assumed.

## 40-deploy.md

# Deploy evidence

Deploy URL: none
Build status: skip
Health check: skip
E2E: skip
Verdict: SKIPPED
Reason: Non-frontend repo — deploy verification not applicable
Checked at: 2026-12-13T18:28:53Z

## 45-decisions.md

Condition: Pipeline mode for /home/dbueno/projects/my-engineering-standards/specs/046-one-agent-per-task
Options: lite, full
Chosen: full
Why: classifier: 54 named path(s) include '**/*Auth*', outside docs/, specs/, *.md and scripts/
Reversibility: append a new entry with an explicit lite or full token
At: 2026-12-13T16:51:26Z

Condition: Pipeline profile for /home/dbueno/projects/my-engineering-standards/specs/046-one-agent-per-task
Options: single, split
Chosen: single
Why: class: implementer=frontier verifier=frontier; rule=frontier-class
Reversibility: append a new entry with an explicit --profile token
At: 2026-12-13T17:00:12Z


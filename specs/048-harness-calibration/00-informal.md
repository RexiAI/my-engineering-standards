# 048 — Harness calibration: measure the solo/split boundary

Status: informal spec, raw material only. **Stage 1 for spec 048 has not been
run.** There is no `10-tasks.md` and no `20-acceptance/` here; those are written
by a later `/spec` pass, not by this file.

Depends on `specs/046-one-agent-per-task/` (Part 1: ADR, capability config,
resolver, split guard, risk profile) and `specs/047-retire-extra-pipeline-agents/`
(Part 2: four-agent cast, scripted evidence, OpenCode loadability). Together
046 and 047 ship the four-agent cast, the resolver, and the declared capability
config with both classes set to `unknown`. They deliberately bake in no measured
result: the class boundary between `frontier` and `standard`/`small` is a
hypothesis. This spec is the experiment that turns it into a measurement.

Source of the shape (not of the percentages):
<https://claude.dev/blog/unhobbling-agent-harnesses/?via=dailydev> — Lance
Martin, "Unhobbling agent harnesses", claude.dev, 2026-12-08. The published
deltas are Claude-family measurements on a support-desk benchmark. Do not
transplant them; measure locally with the existing eval harness (ADR 0022) and
the committed `runs.jsonl` schema (ADR 0027).

## Why this is its own spec

046 and 047 change what the pipeline *is*: resolver, config, agents, scripts.
They cannot also prove the new cast is at least as good as the old chain,
because that requires archived specs, repeated runs on two profiles, and a 2–4
week wait for post-merge defects. Mixing an experiment with a refactor lets an
unmeasured refactor call itself validated. 046/047 therefore ship with `unknown`
capability and a conservative split default; 048 answers which class belongs on
which side.

## Hypothesis

For the fast / flash class (today's OpenCode roster, the class the resolver puts
in `split`), a solo builder (`profile=single`, one implementing agent plus the
scripted gates) is not worse on outcome quality than the current chain and the
split profile, while costing fewer tokens and less wall time. For the frontier
class, solo is already the default and needs no second context. For the unknown
class, split remains the conservative default until a recorded verdict says
otherwise.

A second hypothesis, tested by the same runs: the escalation rule (same gate
fails twice for the same cause → one solo→split switch, then stop) catches the
runs where solo is actually insufficient, so an escalation rate above the
pre-registered bound means the class boundary is wrong, not that the loop needs
more retries.

## Design

- **Same spec, same model, two profiles.** Each sampled archived spec runs twice
  under the same pinned model for that class: once `profile=single`, once
  `profile=split`. No other variable changes — same repo state, same gate
  scripts, same thresholds, same harness pin.
- **Outcome grading only.** The eval task grades the finished work: gates green,
  scenario traceability, mutation evidence, deployed behaviour where the spec had
  a deploy lane, and the PR diff. It never asserts a stage count, an agent call
  count, or a handoff sequence. A stage-count assertion would reward the shape
  being tested and is the anti-pattern the article measured.
- **Blind-ish review.** The human/PR review sees the diff without being told
  which profile produced it where that is practical; when it is not, record the
  breach rather than pretending the review was blind.
- **Reuse the harness.** `evals/` with `task.toml`, `environment/`, `tests/`,
  `solution/`, `instruction.md`; records land in `runs.jsonl` through
  `scripts/record-gate-run.sh` under a `specSlug` for this experiment. No schema
  key is added: token telemetry beyond the current schema would need its own ADR.
- **Paired runs, not a leaderboard.** Report per-spec deltas and the aggregate,
  so one hard spec does not get averaged away by cheap ones.

## Sample

- 10–15 archived specs from `docs/changes/NNN-*`, chosen before the first run
  and listed by slug.
- Each labelled `low`, `medium`, or `high` complexity, with the label assigned
  from the archived spec's own scope, not from the run result.
- Include at least two `high`-risk specs (auth, payments, PII, migrations, or a
  risk-path diff). Those only confirm that human review is forced on both
  profiles; they are not evidence that more agents help.
- Exclude specs that never ran the full gate set or whose repo state cannot be
  reconstructed, and record every exclusion with its reason.

## Metrics

Per run, from the record and the PR:

- tokens consumed (input + output, split by stage if the ledger has it);
- wall-clock time from stage start to PR opened;
- gates green on the first try, per gate id;
- retries and remediation passes actually used (bounded by max 3 per phase);
- escalations (solo→split switches, human stops, ambiguity stops);
- mutation score (covered and including-no-coverage), threshold 80 unchanged;
- PR review changes requested / review iterations;
- post-merge defects over 2–4 weeks, matched to the spec that introduced them.

Quality is the primary axis. A token saving with a worse outcome is a failure,
not a trade-off.

## Pre-registered success criteria

Fixed before the first run, in the pre-registration file, as numbers with units.
Draft defaults to be confirmed at 048's own Stage 1 — they are placeholders, not
measured results:

- **Quality:** outcome score not below the current chain on every sampled spec;
  no sampled spec regresses from pass to fail.
- **Token saving:** ≥ 25% fewer tokens on the fast class, measured as the paired
  median across the sample.
- **Wall time:** not worse than the current chain; a saving is recorded but not
  required.
- **Escalation rate:** ≤ 2 of the sampled runs escalate from solo to split, and
  no escalation is caused by a gate the split run then passes unchanged.
- **Post-merge defects:** no increase over the current chain's rate for the
  sampled specs.

Any criterion that cannot be measured (for example, too few post-merge weeks)
is recorded as unmet, never as passed by default.

## Decision rule

- The class boundary in `config/capability.local.env.example` changes only in a
  later PR, and only after a recorded `Verdict:` in the pre-registration file.
- A verdict names the measured deltas and the sample size; “looks better” is not
  a verdict.
- If quality is equal and the saving missed the token threshold, the boundary
  stays where 046 put it. A missed saving is not a reason to add agents.
- If quality regresses under solo, the boundary moves toward split for that
  class and the regression is named per spec.
- If escalation exceeds the bound, solo is insufficient for that class even when
  the aggregate looks cheaper; split wins.

## Class-boundary calibration

- Calibrate per runtime, not globally: the OpenCode fast class and the
  Antigravity frontier tier have different goldilocks points.
- Calibrate per model: a model change invalidates the boundary. Re-run the same
  sample after any implementer or verifier model change, and record the new
  verdict before trusting the old class mapping.
- A model upgrade that makes solo pass on the previously-split sample moves the
  boundary toward solo only after the re-run; a downgrade moves it toward split
  without waiting for a defect.
- The capability file stays the only place the class is declared; the resolver
  stays the only place it is mapped to a profile. Calibration changes a value,
  never the rule.

## Non-goals

- No gate, threshold, or conformance-tier change.
- No new token-telemetry schema key; that needs its own ADR.
- No claim that the article's percentages transfer to another model family or
  runtime.
- No model or provider ids in general docs.
- No removal of the human gate in normal mode.

## Token/time telemetry prerequisite

Spec 046 dropped its budget-signal task because the signal had no source: no
producer exists today. `SPEC_TOKEN_SPENT` has no writer — no agent, script, or
harness surface sets it — so a script that printed a "remaining budget" would be
displaying a number nothing measures. The same is true of `SPEC_TIME_ELAPSED_SEC`.

Two of this spec's metrics therefore have no producer either: "tokens consumed"
and "wall-clock time from stage start to PR opened" are read from a ledger that
does not record them. This spec's §Metrics depends on closing that gap first.

048 must, before its first calibration run:

1. **Add a producer.** Either the harness records spend as it runs, or a
   post-run collector derives it from the provider ledger the run already leaves
   behind. Name the producer and the artifact it writes; a value with no writer is
   the exact defect 046/047 refused to ship.
2. **Declare the schema.** If the producer needs new `runs.jsonl` fields, 048
   carries its own ADR for that schema change (ADR 0027 governs the current
   schema, and 046/047's and this spec's non-goals both forbid an unrecorded key).
   A producer that fits the existing schema needs no ADR, and that is the
   preferred shape.
3. **Prove it on one run before the sample.** One recorded run with a non-zero
   token and time value, from the real harness, is the gate that the producer
   works; a hand-computed fixture is not proof.

The pre-registered success criteria in §Pre-registered success criteria name a
token saving. If the producer cannot be built without a schema ADR that 048
declines to carry, the token criterion is recorded as unmet — never as passed by
default — and the quality criterion still decides the boundary.

This prerequisite is why neither 046 nor 047 ships `scripts/stage-budget.sh` or
any `SPEC_TOKEN_SPENT` requirement: shipping the reader without the writer would
have made the pipeline display a budget it cannot observe.

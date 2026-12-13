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
**Files:** `docs/adr/0031-one-agent-per-task.md` (new; use the next free number if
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

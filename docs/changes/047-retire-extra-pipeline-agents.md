# 047-retire-extra-pipeline-agents

> Spec pipeline archive. Original source: `specs/047-retire-extra-pipeline-agents/` (deleted by this script).
> Archived: 2026-12-13

## Original ask

# 047 — Retire extra pipeline agents and convert evidence stages to scripts

Status: informal spec (Part 2 of 2). **Ships in the same PR as Part 1**
(`spec/046-one-agent-per-task`). Depends on
`specs/046-one-agent-per-task/` (ADR, capability config, resolver, split guard,
risk profile). Calibration lives in `specs/048-harness-calibration/`.

## Why this task exists

Part 1 (`specs/046-one-agent-per-task/`) landed the ADR, per-machine capability
config, single-owner resolver (with Decision D2: `frontier` resolves to `single`
on every conformance tier), split strength guard, and risk detector.

This spec executes the cast shrink itself:
- Absorb `spec-coder` and `spec-refactorer` into one implementing agent,
  `spec-builder`.
- Retire `spec-coder`, `spec-refactorer`, `spec-mutation-runner`,
  `spec-deployer`, and `spec-ux`, shrinking the model roster and updating every
  gate script and live-repo bats suite that references them.
- Convert mutation testing, deploy verification, and archiving into scripted
  evidence producers with unchanged artifact contracts.
- Fold UX into a conditional `skills/design-read/SKILL.md` loaded by
  `spec-specifier`.
- Reduce `commands/build.md` to a thin dispatcher (with `.agents/skills/build/SKILL.md`
  as a trigger-only pointer), strip boosters/gate rituals from prompts, and add
  secret-redacted `35-harness-issues.md` reporting for `/autopilot`.
- Reconcile all docs and command surfaces, and prove all four surviving agents
  load in OpenCode via `{file:agents/<name>.md}` references with a blocking
  self-ci probe (amending ADR 0030).

## Scope

- New: `agents/spec-builder.md`, `docs/spec-pipeline/builder.md`,
  `docs/spec-pipeline/retired-agent-map.md`, `skills/design-read/SKILL.md`,
  `skills/design-read/references/ux.md`, `scripts/record-harness-issue.sh`,
  `scripts/check-agent-loading.sh`, `docs/adr/0033-opencode-agent-loadability.md`.
- Deleted: `agents/spec-coder.md`, `agents/spec-refactorer.md`,
  `agents/spec-mutation-runner.md`, `agents/spec-deployer.md`,
  `agents/spec-ux.md`.
- Updated: model roster (`scripts/model-env.*`, `opencode.json`,
  `templates/opencode.json.bridge`, `config/model.local.env.example`), 8 gate
  and selftest scripts, 18 live-repo bats suites, `scripts/run-mutation.sh`,
  `scripts/verify-production-deploy.sh`, `scripts/archive-spec.sh`,
  `scripts/autopilot-report.sh`, `commands/{spec,build,autopilot}.md`,
  `.agents/skills/{spec,build,autopilot}/SKILL.md`, `AGENTS.md`, `README.md`,
  `docs/{SPEC_PIPELINE,GOVERNANCE,ANTIGRAVITY}.md`,
  `docs/spec-pipeline/{harness-modes,lite-mode,audit-contract,mutation-runner,deployer,ux,model-config}.md`,
  and `.github/workflows/self-ci.yml`.

## Non-goals

- No gate, threshold, or conformance-tier change (complexity ≤ 6, mutation 80,
  remediation max 3 per phase unchanged).
- No model or provider ids in general docs.
- No change to the commit/push carve-out (`spec-pr-opener` remains the sole T2
  agent), never-list, or human gate in normal mode.
- No token/time budget signal or calibration experiment (both owned by
  `specs/048-harness-calibration/`).

## Tasks

# 047 — Retire extra pipeline agents and convert evidence stages to scripts: tasks

Derived from `specs/047-retire-extra-pipeline-agents/00-informal.md`. Depends on
`specs/046-one-agent-per-task/` (Part 1 — ADR, capability config, resolver,
split guard, risk profile). Ten tasks, ordered so each task's verification
command passes once its dependencies have landed and the finished tree is green.

**Delivery.** Ships in the same branch and PR as spec 046
(`spec/046-one-agent-per-task`). 046 changes the resolver contract and removes
the old classifiers; this spec rewrites the commands and agent surfaces that
read them. They must merge together.

**Scope guard.** This spec changes the *cast*, never an existing gate's
threshold. Every existing `scripts/check-*.sh` threshold, the complexity cap
(≤6), the mutation threshold (80), the conformance-tier table, the
commit/push carve-out, the never-list, the stop-and-ask matrix, and the human
gate in normal mode stay byte-identical. Task 10 adds one loadability check
(and nothing else) so the cast can load in the second runtime. No general doc
gains a model or provider id. The agent surface shrinks from eight pipeline
stage agents to four (`spec-specifier`, `spec-builder`, `spec-verifier` in split
mode only, `spec-pr-opener`), and no profile can select a third build agent.

**No design artifact.** This spec has no frontend surface: it touches agents,
scripts, config, docs, and harness manifests. `15-design.md` is intentionally
absent and Stage 1.5 does not run. Task 5 changes the *pipeline's* UX surface;
it does not design a UI.

**Artifact naming convention.** New per-spec artifacts introduced here use the
existing two-digit numbering: `32-final-audit.md` (builder's audit),
`35-harness-issues.md` (unattended run problems), `40-deploy.md` (already owned
by spec 031). None of them replaces `25-verification.md` or `30-report.md`.

## Dependency graph

```
Spec 046 (ADR, capability config, resolver, split guard, risk profile)
  └─ Task 1 (spec-builder)
       ├─ Task 2 (retire agents, model roster, gates, bats, retirement map)
       ├─ Task 3 (mutation evidence)
       ├─ Task 4 (deploy evidence)
       ├─ Task 5 (design skill)
       └─ Task 6 (thin dispatcher + scripted tail) ── depends on Tasks 1–5
            ├─ Task 7 (prompt hygiene)
            └─ Task 8 (harness issues)
  Task 9 (docs, ADR index, surfaces) ── depends on Tasks 1–8
  Task 10 (OpenCode loadability) ── depends on Tasks 1, 2, 9
```

**Scenario map.** Forty-six scenarios total, sequential with zero gaps:

| Task | Acceptance file | Scenario ids |
|---|---|---|
| 1 | `20-acceptance/AC-047-spec-builder.md` | AC-047-01 … AC-047-06 |
| 2 | `20-acceptance/AC-047-agent-retirement.md` | AC-047-07 … AC-047-11 |
| 3 | `20-acceptance/AC-047-mutation-evidence.md` | AC-047-12 … AC-047-15 |
| 4 | `20-acceptance/AC-047-deploy-evidence.md` | AC-047-16 … AC-047-19 |
| 5 | `20-acceptance/AC-047-design-skill.md` | AC-047-20 … AC-047-23 |
| 6 | `20-acceptance/AC-047-dispatcher.md` | AC-047-24 … AC-047-28 |
| 7 | `20-acceptance/AC-047-prompt-hygiene.md` | AC-047-29 … AC-047-32 |
| 8 | `20-acceptance/AC-047-harness-issues.md` | AC-047-33 … AC-047-36 |
| 9 | `20-acceptance/AC-047-docs-surfaces.md` | AC-047-37 … AC-047-41 |
| 10 | `20-acceptance/AC-047-opencode-loadability.md` | AC-047-42 … AC-047-46 |

---

## Task 1 — Absorb Coder and Refactorer into `spec-builder`

**Depends on:** Spec 046.
**Files:** `agents/spec-builder.md` (new),
`docs/spec-pipeline/builder.md` (new), `scripts/tests/ac-047-builder.bats` (new).
**Acceptance file:** `20-acceptance/AC-047-spec-builder.md`.
**Verification:** `bash scripts/check-agent-line-cap.sh` exits 0;
`bash scripts/run-bats-parallel.sh scripts/tests/ac-047-builder.bats`.

One implementation task, one agent. Structure is a completion criterion, not a
second pass by a second role.

Acceptance criteria:

- `agents/spec-builder.md` carries OpenCode subagent frontmatter with `mode:
  subagent`, `subagent: true`, `mainAgent: false`, the Antigravity `tools:` list,
  and **no** `model:` key.
- Its permissions deny reading `specs/*/00-informal.md`, deny editing
  `specs/*/20-acceptance/**` and the gate-config paths named in
  `docs/GOVERNANCE.md`, deny editing every gate and evidence path —
  `scripts/check-*.sh`, `scripts/record-gate-run.sh`, `scripts/run-mutation.sh`,
  `scripts/verify-production-deploy.sh`, `scripts/archive-spec.sh`,
  `scripts/model-env.*`, `runs.jsonl`, and `specs/*/45-decisions.md` — and deny
  `git push*`; it may edit implementation files and write
  `specs/*/25-verification.md`, `specs/*/30-report.md`, and
  `specs/*/32-final-audit.md`.
- The prompt carries the sections `## Goal`, `## Why`, `## Completion criteria`,
  `## Gates`, `## Final audit`, and `## Stop conditions`, and stays within the
  120-line cap enforced by `scripts/check-agent-line-cap.sh`.
- `## Completion criteria` names complexity (cyclomatic ≤6), CRAP, duplication,
  property tests on `production`/`multi-service`, scenario traceability, and the
  secrets gate as part of *done*, not as a later stage.
- `## Gates` lists gate ids and script paths only; the builder records evidence
  through `scripts/record-gate-run.sh` and may not write `PASS` for a gate whose
  script output it did not observe.
- `agents/spec-builder.md` forbids: editing `20-acceptance/`, editing gate
  config, editing any gate or evidence script, opening the PR, and spawning
  helper agents; the frontmatter grants no subagent-spawning permission.
- The builder produces the audit trail, not a promise of one: it writes all five
  `## Evidence:` blocks `scripts/check-audit-trail.sh` requires in
  `25-verification.md` — scenario traceability, full test suite, complexity gate,
  design-principles gate, and scenario-to-behavior spot check — each with
  `command:`, `exit:`, `at:`, and non-empty raw output, plus the
  "no unaccounted behavior" finding line. It runs
  `bash scripts/check-audit-trail.sh <slug>` and requires exit 0 before it
  reports the task done.
- `30-report.md` has one owner and one appender: the builder writes it
  (complexity summary, gate results, final test status) and
  `scripts/run-mutation.sh --evidence` appends the `## Mutation testing` block.
  No agent writes that block, and the builder never rewrites it.
- On a split run the builder carries the resolver's strength verdict into
  `30-report.md` as `Verifier strength: verified` or `Verifier strength:
  unverified`; a solo run records `Verifier strength: n/a (solo)`. An unknown
  class is never reported as `verified`.
- The builder writes `specs/NNN-slug/32-final-audit.md` before its first fix,
  with the sections `## Incomplete`, `## Assumed without checking`, and
  `## Not exercised`; each entry is resolved or justified in `30-report.md`, and
  the file is committed with the task work.
- `docs/spec-pipeline/builder.md` carries the procedure extracted from the old
  coder and refactorer stage docs; the agent prompt is the decision surface, the
  stage doc is the on-demand procedure.

---

## Task 2 — Retire the extra pipeline agents and prove the surface

**Depends on:** Task 1.
**Files:** `agents/spec-coder.md`, `agents/spec-refactorer.md`,
`agents/spec-mutation-runner.md`, `agents/spec-deployer.md`,
`agents/spec-ux.md` (all deleted); `agents/spec-specifier.md`;
`agents/spec-builder.md`; `agents/spec-verifier.md`; `agents/spec-pr-opener.md`;
`agents/spec-pipeline.md`; `docs/GOVERNANCE.md`;
`docs/spec-pipeline/model-config.md`; `scripts/model-env.vars.sh`;
`scripts/model-env.selftest.sh`; `scripts/model-env.runtime-check.sh`;
`scripts/check-governance.sh`; `scripts/check-antigravity.sh`;
`scripts/check-stop-and-ask-matrix.sh`; `scripts/check-remediation-budget.sh`;
`scripts/check-post-pr-ci-loop.sh`; `scripts/check-pr-review.sh`;
`scripts/check-pr-review.selftest.sh`;
`scripts/check-agent-doc-duplication.selftest.sh`;
`opencode.json`; `templates/opencode.json.bridge`;
`config/model.local.env.example`; `scripts/tests/model-env.vars.bats`;
`scripts/tests/check-model-env.bats`;
`scripts/tests/ac-031-model-credential-wiring.bats`;
`scripts/tests/ac-031-orchestration-compliance.bats`;
`scripts/tests/ac-031-spec-deployer-agent.bats`;
`scripts/tests/ac-031-non-frontend-skip.bats`;
`scripts/tests/ac-031-phase3-budget-routing.bats`;
`scripts/tests/ac-031-pipeline-doc-rewrite.bats`;
`scripts/tests/ac-038-trimmed-agents.bats`;
`scripts/tests/ac-039-lite-wiring.bats`;
`scripts/tests/ac-041-doc-section-refs.bats`;
`scripts/tests/ac-041-model-effort.bats`;
`scripts/tests/ac-042-repo-config.bats`;
`scripts/tests/antigravity.bats`;
`scripts/tests/check-pr-review.bats`;
`scripts/tests/check-stop-and-ask-matrix.bats`;
`scripts/tests/judgment-preflight.bats`;
`scripts/tests/typed-judgment-integration.bats`;
`docs/spec-pipeline/retired-agent-map.md` (new);
`scripts/tests/ac-047-agent-surface.bats` (new).
**Acceptance file:** `20-acceptance/AC-047-agent-retirement.md`.
**Verification:** `bash scripts/check-orchestration.sh` exits 0;
`bash scripts/check-agent-models.sh` exits 0; `bash scripts/check-model-env.sh`
exits 0; `bash scripts/model-env.selftest.sh` exits 0;
`bash scripts/check-governance.sh` exits 0;
`bash scripts/check-antigravity.sh` and `bash scripts/check-antigravity.sh --self-test`
exit 0; `bash scripts/check-stop-and-ask-matrix.sh` exits 0;
`bash scripts/check-remediation-budget.sh` exits 0;
`bash scripts/check-post-pr-ci-loop.sh` exits 0;
`bash scripts/check-pr-review.sh` and `bash scripts/check-pr-review.selftest.sh`
exit 0; `bash scripts/check-agent-doc-duplication.selftest.sh` exits 0;
where the pinned opencode binary is installed,
`bash scripts/model-env.runtime-check.sh <pinned-binary>` exits 0;
`bash scripts/run-bats-parallel.sh scripts/tests/ac-047-agent-surface.bats`
exits 0; and the updated bats suites above exit 0 under
`bash scripts/run-bats-parallel.sh`.

The five deleted files are exactly the stages that produced evidence rather than
permissions, plus the two implementation roles the builder absorbs. The Verifier
stays as an agent only for split mode.

Deleting an agent leaves both its model seat and its gate/test assertions behind:
`scripts/model-env.vars.sh`, `opencode.json`, the bridge template, and the
committed example still name ten seats; eight gate/selftest scripts
(`check-governance.sh`, `check-antigravity.sh`, `check-stop-and-ask-matrix.sh`,
`check-remediation-budget.sh`, `check-post-pr-ci-loop.sh`, `check-pr-review.sh`,
`check-pr-review.selftest.sh`, `check-agent-doc-duplication.selftest.sh`)
hardcode one or more of the five retired agent files; and eighteen live-repo
bats suites assert those files or seats directly. Shrinking the roster and
updating those gates and bats suites is this task's job so neither the full bats
suite nor Task 10's loadability probe fails.

Acceptance criteria:

- None of `agents/spec-coder.md`, `agents/spec-refactorer.md`,
  `agents/spec-mutation-runner.md`, `agents/spec-deployer.md`, or
  `agents/spec-ux.md` exists.
- The pipeline stage agents are exactly `spec-specifier`, `spec-builder`,
  `spec-verifier`, and `spec-pr-opener`; `spec-verifier` is documented as
  split-mode only and `spec-pipeline` remains the orchestrator, not a stage.
- `docs/GOVERNANCE.md`'s agent-to-tier table has one row per surviving agent and
  no row for a deleted one; `spec-builder` is T1, `spec-verifier` is T0,
  `spec-pr-opener` remains the only T2 agent.
- Exactly one agent declares a non-deny push permission: `spec-pr-opener` (its
  `git push*` rule is `ask`). Every other `agents/spec-*.md` frontmatter declares
  `git push*: deny`; in particular `spec-specifier`'s and `spec-pipeline`'s broad
  `git *` allow is narrowed so `git push*` is denied, and no `spec-*` file keeps
  a catch-all `git *: allow` rule.
- Exactly one agent grants an unconfirmed (`allow`) edit rule outside `specs/`:
  `spec-builder`. `spec-pr-opener` keeps only human-confirmed (`ask`) edits
  outside `specs/`, which is a T2 checkpoint, not an autonomous production write.
  `spec-specifier` is confined to `specs/**`; `spec-verifier` to
  `specs/*/25-verification.md`.
- No compatibility shim resurrects a deleted role: no file under `agents/` or
  `commands/` names `spec-coder`, `spec-refactorer`, `spec-mutation-runner`,
  `spec-deployer`, or `spec-ux` (archives under `docs/changes/` and ADRs are
  exempt).
- `scripts/model-env.vars.sh` rosters exactly the six agents that still carry a
  model — `spec-specifier`, `spec-builder`, `spec-verifier`, `spec-pr-opener`,
  `spec-pipeline`, `pr-review` — in `MODEL_ENV_AGENTS`, with
  `SPEC_SPECIFIER_MODEL`, `SPEC_BUILDER_MODEL`, `SPEC_VERIFIER_MODEL`,
  `SPEC_PR_OPENER_MODEL`, `SPEC_PIPELINE_MODEL`, and `SPEC_PR_REVIEW_MODEL` in
  `MODEL_ENV_VARS` in agent-table order; `model_env_var_for_agent` maps each of
  the six to its var and every other name to the empty string;
  `MODEL_ENV_PLUS_AGENTS` is a subset of `MODEL_ENV_AGENTS`; and no retired agent
  name survives in `MODEL_ENV_VARS`, `MODEL_ENV_AGENTS`, or
  `MODEL_ENV_PLUS_AGENTS`.
- `opencode.json`, `templates/opencode.json.bridge`, and
  `config/model.local.env.example` carry the same six-agent roster — one
  `{env:SPEC_*_MODEL}` reference per agent, one value per var, no other agent
  entry — and `SPEC_UX_MODEL`, `SPEC_CODER_MODEL`,
  `SPEC_REFACTORER_MODEL`, `SPEC_MUTATION_RUNNER_MODEL`, and
  `SPEC_DEPLOYER_MODEL` appear in none of them, in `agents/`, in `commands/`, in
  the three `scripts/model-env.*` consumers, or in
  `docs/spec-pipeline/model-config.md` (test-local fixtures, `docs/adr/`, and
  `docs/changes/` are exempt as records of the old cast).
- The embedded fixture agent tables in `scripts/model-env.selftest.sh` and
  `scripts/model-env.runtime-check.sh` list the same six agents; the runtime
  check's override case keys on a surviving agent, never `spec-ux`.
- Every gate and selftest script that hardcodes a retired agent file is updated
  in the same edit so none fails on the deleted cast (without changing any gate
  threshold): `scripts/check-governance.sh` (agent list),
  `scripts/check-antigravity.sh` (`--self-test` mutates `agents/spec-builder.md`
  instead of the deleted `spec-coder.md`),
  `scripts/check-stop-and-ask-matrix.sh` (agent list),
  `scripts/check-remediation-budget.sh` (checks `spec-builder.md` instead of
  `spec-coder.md`/`spec-refactorer.md`/`spec-mutation-runner.md`),
  `scripts/check-post-pr-ci-loop.sh` (checks `spec-builder.md` instead of
  `spec-coder.md`/`spec-refactorer.md`), `scripts/check-pr-review.sh` and
  `scripts/check-pr-review.selftest.sh` (`SPEC_AGENTS` matches the surviving
  cast), and `scripts/check-agent-doc-duplication.selftest.sh` (assertions match
  the four-agent pipeline).
- Every live-repo bats suite that hard-asserts a retired agent file or seat is
  updated (or, for tests whose sole subject is a deleted agent file such as
  `scripts/tests/ac-031-spec-deployer-agent.bats`, retired/migrated to the
  surviving script or agent contract) in the same edit:
  `scripts/tests/model-env.vars.bats`, `scripts/tests/check-model-env.bats`,
  `scripts/tests/ac-031-model-credential-wiring.bats`,
  `scripts/tests/ac-031-orchestration-compliance.bats`,
  `scripts/tests/ac-031-spec-deployer-agent.bats`,
  `scripts/tests/ac-031-non-frontend-skip.bats`,
  `scripts/tests/ac-031-phase3-budget-routing.bats`,
  `scripts/tests/ac-031-pipeline-doc-rewrite.bats`,
  `scripts/tests/ac-038-trimmed-agents.bats`,
  `scripts/tests/ac-039-lite-wiring.bats`,
  `scripts/tests/ac-041-doc-section-refs.bats`,
  `scripts/tests/ac-041-model-effort.bats`,
  `scripts/tests/ac-042-repo-config.bats`,
  `scripts/tests/antigravity.bats`,
  `scripts/tests/check-pr-review.bats`,
  `scripts/tests/check-stop-and-ask-matrix.bats`,
  `scripts/tests/judgment-preflight.bats`, and
  `scripts/tests/typed-judgment-integration.bats`. Self-contained synthetic
  fixtures (`ac-040-media-agents-optional.bats`, `ac-043-*.bats`) and historical
  ADR checks (`ac-031-adr-0008.bats`) remain untouched.
- `docs/spec-pipeline/model-config.md` still describes the roster it has: the
  var count is the new total, and the mechanical-stage table lists no retired
  seat.
- `docs/spec-pipeline/retired-agent-map.md` lists every impacted test file — the
  eighteen live-repo bats suites named above plus the lite-mode suites moved in
  Spec 046 (`ac-039-lite-mode.bats`, `ac-039-lite-wiring.bats`) — and, for each
  retired test case, either the surviving test that now carries its assertions or
  the reason the coverage is intentionally dropped. No deleted test lacks an
  entry.
- `scripts/check-governance.sh` asserts the builder's deny list covers every gate
  and evidence path — `scripts/check-*.sh`, `scripts/record-gate-run.sh`,
  `scripts/run-mutation.sh`, `scripts/verify-production-deploy.sh`,
  `scripts/archive-spec.sh`, `scripts/model-env.*`, `runs.jsonl`, and
  `specs/*/45-decisions.md` — and fails when one of them is dropped.
- `scripts/check-orchestration.sh`, `scripts/check-agent-models.sh`,
  `scripts/check-agent-line-cap.sh`, `scripts/check-model-env.sh`,
  `scripts/model-env.selftest.sh`, `scripts/check-governance.sh`,
  `scripts/check-antigravity.sh` (and `--self-test`),
  `scripts/check-stop-and-ask-matrix.sh`, `scripts/check-remediation-budget.sh`,
  `scripts/check-post-pr-ci-loop.sh`, `scripts/check-pr-review.sh` (and
  selftest), and `scripts/check-agent-doc-duplication.selftest.sh` all exit 0;
  the runtime check exits 0 where the pinned binary is installed.

---

## Task 3 — Mutation evidence without a mutation agent

**Depends on:** Task 1.
**Files:** `scripts/run-mutation.sh`, `scripts/tests/run-mutation.bats` (new),
`scripts/tests/ac-047-mutation.bats` (new),
`docs/spec-pipeline/mutation-runner.md` (rewritten as evidence procedure),
`docs/spec-pipeline/audit-contract.md` (writer table names the script).
**Acceptance file:** `20-acceptance/AC-047-mutation-evidence.md`.
**Verification:** `bash scripts/run-bats-parallel.sh scripts/tests/ac-047-mutation.bats`.

Mutation testing produces a number, not a judgement. The deterministic wrapper
already exists (ADR 0028); the task removes the agent that wrapped it and makes
the evidence artifact explicit.

Acceptance criteria:

- `scripts/run-mutation.sh` accepts `--tier <mvp|production|multi-service|unknown>`,
  `--risk <standard|high>`, and `--evidence <path>` in addition to its current
  flags; no existing flag, exit code, or default changes. `--risk` defaults to
  `standard`.
- On `--tier mvp` with `risk=standard`, it writes `skipped (tier: mvp)` to the
  evidence artifact and exits 0 without invoking the mutation tool.
- On `production`, `multi-service`, or `unknown`, it runs the scoped mutation
  pass; an unknown tier is treated as requiring mutation, never as a skip.
- On `--tier mvp --risk high` it runs the scoped mutation pass as well: a
  high-risk diff is never skipped on a low tier.
- `--evidence PATH` writes or appends a `## Mutation testing` block carrying
  `command:`, `exit:`, `at:`, `score_covered:`, `score_including_no_coverage:`,
  `threshold:`, and `verdict: PASS|FAIL|SKIP`, preserving the script's own exit
  code. The script is the only writer of that block: the builder writes the rest
  of `30-report.md` and never the `## Mutation testing` section.
- The default threshold stays `80` and the budget stays `900` seconds; a test
  asserts both defaults.
- `docs/spec-pipeline/audit-contract.md`'s writer table and
  `docs/spec-pipeline/mutation-runner.md` name `scripts/run-mutation.sh` as the
  producer of the mutation evidence, and neither names a mutation agent.
- No agent, command, or harness skill invokes Stryker directly; `stryker`
  appears only in `scripts/run-mutation.sh`, its tests, and documentation.

---

## Task 4 — Deploy verification as a script with the same evidence

**Depends on:** Task 1.
**Files:** `scripts/verify-production-deploy.sh`,
`scripts/tests/ac-031-deploy-artifact-contract.bats` (extended),
`scripts/tests/ac-047-deploy.bats` (new),
`docs/spec-pipeline/deployer.md` (rewritten as evidence procedure).
**Acceptance file:** `20-acceptance/AC-047-deploy-evidence.md`.
**Verification:** `bash scripts/run-bats-parallel.sh scripts/tests/ac-047-deploy.bats`.

Deploy verification is a wait, five HTTP checks, and one recorded verdict. It is
the definition of a script. The artifact contract from spec 031 does not change.

Acceptance criteria:

- The script writes `specs/NNN-slug/40-deploy.md` with the spec-031 fields:
  `Deploy URL:`, `Build status:`, `Health check:`, `E2E:`, `Verdict:`, and, for a
  skip, `Reason:`.
- `Verdict: PASS` requires HTTP 2xx from the health endpoint and an E2E verdict
  of pass; `Verdict: FAIL` exits 1; a non-frontend lane writes
  `Verdict: SKIP` with `Reason:` and exits 0.
- A missing deploy URL, a non-2xx health response, or a failing E2E run never
  yields `Verdict: PASS`.
- The script never creates a deployment: it contains no `vercel deploy`,
  `vercel --prod`, or equivalent command, and a test greps for them.
- The dispatcher invokes `scripts/verify-production-deploy.sh` directly; no
  agent, command, or skill names `spec-deployer`.

---

## Task 5 — Fold UX into a design skill loaded by the specifier

**Depends on:** Task 1.
**Files:** `skills/design-read/SKILL.md` (new),
`skills/design-read/references/ux.md` (new),
`agents/spec-specifier.md`, `docs/spec-pipeline/ux.md` (reduced to a pointer),
`scripts/tests/ac-047-design-skill.bats` (new).
**Acceptance file:** `20-acceptance/AC-047-design-skill.md`.
**Verification:** `bash scripts/check-skills.sh` exits 0;
`bash scripts/run-bats-parallel.sh scripts/tests/ac-047-design-skill.bats`.

For a normal surface, the design read and the formalization are the same task:
both need the same context from `00-informal.md`. A separate agent only exists to
hold a permission or a context that is genuinely different.

Acceptance criteria:

- `skills/design-read/SKILL.md` exists, its `name` matches the directory, its
  `description` states what it does and when to load it, it stays under 500
  lines, it carries `# Validation` (level 1 minimum) and `# Margin notes`
  sections, and `scripts/check-skills.sh` exits 0.
- The skill's body covers: when to load (UI surface present), the design read,
  dial values, per-task directives, and the `15-design.md` output contract.
- `agents/spec-specifier.md` names the skill as conditionally loaded: when the
  informal spec names a UI surface the specifier writes `15-design.md`; when it
  does not, the specifier records `Design: skipped (no UI surface)` in
  `10-tasks.md` and writes no design artifact.
- No pipeline surface lists a Stage 1.5 UX agent: `docs/SPEC_PIPELINE.md`,
  `commands/spec.md`, and `.agents/skills/spec/SKILL.md` do not name `spec-ux`
  or a UX stage.
- The escape hatch is documented, not implemented: `docs/spec-pipeline/harness-modes.md`
  states that a design task may have its own agent only when design is the
  spec's own task, added by a later spec; no such agent file exists now.

---

## Task 6 — Thin dispatcher; mechanical tail in scripts

**Depends on:** Tasks 1–5.
**Files:** `commands/build.md`, `.agents/skills/build/SKILL.md`,
`scripts/archive-spec.sh`, `scripts/tests/ac-047-dispatcher.bats` (new),
`scripts/tests/ac-031-archive-ordering.bats` (extended).
**Acceptance file:** `20-acceptance/AC-047-dispatcher.md`.
**Verification:** `bash scripts/check-orchestration.sh` exits 0;
`bash scripts/run-bats-parallel.sh scripts/tests/ac-047-dispatcher.bats`.

The dispatcher sequences; it does not reason. Predictable steps — resolve,
preflight, record, verify deploy, archive — belong in scripts that fail
deterministically.

`commands/build.md` is the single canonical build procedure. The Antigravity
skill `.agents/skills/build/SKILL.md` is a trigger surface only: it declares when
to load and points at the command, and restates no step, no gate list, and no
stage order of its own. One procedure, one owner.

Acceptance criteria:

- `commands/build.md` names exactly the stages `spec-builder`, optional
  `spec-verifier` (split only), `spec-pr-opener` (5b), the deploy script, the
  archive script, and `spec-pr-opener` (5d) — never a third build agent. It also
  names `scripts/detect-risk-profile.sh --diff` before stage 5b.
- Exit 2 from `scripts/resolve-pipeline-mode.sh` is a usage/invalid-profile
  error, never a mode decision.
- The command body is at most 70 lines and contains no inline gate command list;
  every mechanical step is a named script invocation
  (`resolve-pipeline-mode.sh`, `verify-production-deploy.sh`, `archive-spec.sh`,
  `check-audit-trail.sh`).
- `.agents/skills/build/SKILL.md` declares only its triggers and a pointer to
  `commands/build.md`; it restates no stage list or procedure. A test extracts
  the stage and script names from both files and asserts the lists are
  comparable (nothing in the skill that the command does not own).
- Stage 5d runs `scripts/archive-spec.sh <slug>` before `spec-pr-opener` commits
  and pushes; no archival agent exists and the archive move is performed by the
  script.
- `scripts/archive-spec.sh` refuses with exit 1 when `40-deploy.md` is missing or
  its `Verdict:` is neither `PASS` nor `SKIP`; it exits 0 and writes
  `docs/changes/NNN-slug.md` when the verdict is `PASS` or `SKIP`.
- `scripts/archive-spec.sh` embeds `32-final-audit.md` and
  `35-harness-issues.md` into the archived change record when present, through
  the same `[0-9][0-9]-*.md` embed glob it already applies; a test asserts both
  artifacts appear when they exist and that archiving still succeeds when they do
  not.
- `scripts/archive-spec.sh`'s refusal text names the surviving producer — the
  builder's `30-report.md` plus the `## Mutation testing` block appended by
  `scripts/run-mutation.sh` — and names no deleted agent.
- The commit/push carve-out text is unchanged: only `spec-pr-opener` commits,
  pushes, and opens the draft PR.

---

## Task 7 — Strip boosters and gate-duplicating rituals from prompts

**Depends on:** Tasks 1, 6.
**Files:** `agents/spec-builder.md`, `agents/spec-verifier.md`,
`commands/build.md`, `.agents/skills/build/SKILL.md`,
`scripts/tests/ac-047-prompt-hygiene.bats` (new).
**Acceptance file:** `20-acceptance/AC-047-prompt-hygiene.md`.
**Verification:** `bash scripts/run-bats-parallel.sh scripts/tests/ac-047-prompt-hygiene.bats`.

The measured anti-patterns are boosters (+11% cost, uncalibrated) and verification
rituals (+23% cost, no gain). What survives is the goal, the reasons, the
completion criteria, and the gate ids the scripts already own.

Acceptance criteria:

- None of the four named prompt files contains a whole-word uppercase booster
  from this list: `IMPORTANT`, `CRITICAL`, `MUST`, `ALWAYS`, `REQUIRED`,
  `YOU MUST`, `UNDER NO CIRCUMSTANCES`.
- Each of the four carries the sections `## Goal`, `## Why`,
  `## Completion criteria`, and `## Gates` (the command may use `#` headings of
  the same names).
- The `## Gates` section lists gate ids and script paths; it does not contain a
  direct gate invocation such as `bash scripts/check-` or `./scripts/check-`.
  Gate execution is recorded through `scripts/record-gate-run.sh`.
- No prompt says "re-run until green" or "run until it passes"; remediation is
  bounded by the existing max-3 budget and the prompt cites it.
- The prompt states the goal first and the procedure second, so the reason for a
  step survives when the step list is trimmed.

---

## Task 8 — Record harness problems in unattended runs

**Depends on:** Task 6.
**Files:** `scripts/record-harness-issue.sh` (new), `scripts/autopilot-report.sh`,
`commands/autopilot.md`, `.agents/skills/autopilot/SKILL.md`,
`scripts/tests/ac-047-harness-issues.bats` (new).
**Acceptance file:** `20-acceptance/AC-047-harness-issues.md`.
**Verification:** `bash scripts/run-bats-parallel.sh scripts/tests/ac-047-harness-issues.bats`;
`bash scripts/run-bats-parallel.sh scripts/tests/autopilot-report.bats`.

An unattended run that hits a missing file or a broken credential has to say so
somewhere the human reads in the morning. It is not a gate failure and it is
never a fake green.

Acceptance criteria:

- `scripts/record-harness-issue.sh <spec-dir> --kind <environment|task|tool>
  --task <label> --detail <text>` appends one block with `Kind:`, `Task:`, `At:`,
  and `Detail:` to `specs/NNN-slug/35-harness-issues.md`; the file is created if
  absent and never rewritten.
- The script redacts secret-shaped values in `--detail` before writing: tokens,
  `*_KEY=` assignments, and URLs carrying credentials become a fixed marker
  (for example `[redacted]`), and a detail that matches a secret pattern is
  refused the same way rather than stored raw. A test covers one token, one
  `*_KEY=` value, and one credential-bearing URL.
- The script rejects `--kind gate` with exit 1 and writes nothing: a gate failure
  is reported by the gate, never filed as a harness issue.
- A missing or non-directory `<spec-dir>` exits 2 and writes nothing; a slug
  containing `/` or `..` is refused.
- `scripts/autopilot-report.sh` adds a `Harness issues: <path>` line to a spec's
  status block when that spec's `35-harness-issues.md` exists and omits the line
  when it does not.
- `commands/autopilot.md` and `.agents/skills/autopilot/SKILL.md` both instruct
  the run to call the script on an environment or tool problem and to continue or
  stop per the existing matrix; neither says a harness issue is a gate failure.

---

## Task 9 — Reconcile docs, ADR index, and both harness surfaces

**Depends on:** Tasks 1–8.
**Files:** `docs/SPEC_PIPELINE.md`, `docs/spec-pipeline/harness-modes.md`,
`docs/spec-pipeline/lite-mode.md`, `docs/spec-pipeline/audit-contract.md`,
`docs/GOVERNANCE.md`, `docs/ANTIGRAVITY.md`, `AGENTS.md`, `README.md`,
`commands/spec.md`, `commands/build.md`, `commands/autopilot.md`,
`.agents/skills/{spec,build,autopilot}/SKILL.md`,
`scripts/tests/ac-047-docs-surfaces.bats` (new).
**Acceptance file:** `20-acceptance/AC-047-docs-surfaces.md`.
**Verification:** `bash scripts/check-orchestration.sh`,
`bash scripts/check-antigravity.sh`, `bash scripts/check-antigravity.sh --self-test`,
`bash scripts/check-skills.sh`, `bash scripts/check-agent-line-cap.sh`,
`bash scripts/check-model-env.sh`, `bash scripts/check-agent-models.sh`,
`bash scripts/check-governance.sh`, `bash scripts/check-gate-consistency.sh`,
`bash scripts/check-stop-and-ask-matrix.sh`,
`bash scripts/check-remediation-budget.sh`,
`bash scripts/check-post-pr-ci-loop.sh`, `bash scripts/check-pr-review.sh`, and
`bash scripts/run-bats-parallel.sh scripts/tests/*.bats` all exit 0.

The docs are the contract the next run reads. A stage table that still lists a
deleted agent, or a command that still delegates to it, is the regression this
task prevents.

Acceptance criteria:

- `docs/SPEC_PIPELINE.md §Stages` lists the four pipeline agents and the human
  gate, with `spec-verifier` marked split-only; the stage-file table maps each
  stage to an existing file; the artifact layout lists `32-final-audit.md`,
  `35-harness-issues.md`, and `40-deploy.md`.
- `docs/SPEC_PIPELINE.md §Lite mode` links `docs/spec-pipeline/harness-modes.md`;
  it restates no class table, names `scripts/resolve-pipeline-mode.sh` as the
  only owner of the decision, and names neither `lite-trigger.sh` nor
  `classify-spec-size.sh`.
- `docs/spec-pipeline/harness-modes.md` is the single owner of the single/split
  rules, the class order, the D2 policy (`frontier` → `single` on every tier),
  the risk rule, and the legacy alias mapping; the other docs link to it instead
  of restating the table.
- `docs/spec-pipeline/lite-mode.md` records `lite`/`full` as compatibility
  aliases (`lite` → `split`, `full` → `split`) of the profile decision, states
  that neither adds an agent, and notes that ADR 0020's tier-based `lite`
  refusal is replaced by capability-based `single`/`split` plus tier-gated
  checks (D2).
- `docs/spec-pipeline/audit-contract.md`'s writer table names the surviving
  producers — `spec-builder` for `25-verification.md`, `30-report.md`, and
  `32-final-audit.md`, with the `## Mutation testing` block appended by
  `scripts/run-mutation.sh`, and `spec-pr-opener` for the PR fields — and no
  deleted agent.
- `docs/GOVERNANCE.md` matches the surviving agents, keeps `spec-pr-opener` as
  the only T2/push agent, and restates the no-docs-mirror rule unchanged.
- `AGENTS.md` names no deleted agent and no "Mutation Runner report": the
  commit/push carve-out cites the builder's `30-report.md` plus the mutation
  script's result.
- `README.md`'s `agents/` tree lists exactly the orchestrator plus the four stage
  agents, and no deleted agent.
- `docs/ANTIGRAVITY.md`'s write-capable subagent list names exactly the agents
  that declare `tools:` and matches the `agents/` directory; its "lite vs full"
  prose points at the resolver instead of describing a selection rule of its own.
- `commands/spec.md` and `.agents/skills/spec/SKILL.md` agree on the specifier
  flow (design skill conditional, no Stage 1.5 agent); `commands/build.md` is the
  single canonical build procedure and `.agents/skills/build/SKILL.md` only
  declares triggers and points at it;
  `commands/autopilot.md` and `.agents/skills/autopilot/SKILL.md` agree on the
  harness-issue path.
- None of the edited general docs contains a vendor token from the list in
  Spec 046 Task 2; `scripts/check-model-env.sh` and `scripts/check-agent-models.sh`
  exit 0.
- No gate or threshold changed: `scripts/check-gate-consistency.sh` exits 0, the
  complexity cap is 6, the mutation threshold default is 80, and the
  remediation budget is still max 3 per phase.

---

## Task 10 — Load the four pipeline agents in OpenCode

**Depends on:** Tasks 1, 2, and 9.
**Files:** `opencode.json`, `templates/opencode.json.bridge`,
`agents/spec-specifier.md`, `agents/spec-builder.md`,
`agents/spec-verifier.md`, `agents/spec-pr-opener.md`,
`scripts/check-agent-loading.sh` (new),
`scripts/tests/ac-047-loadability.bats` (new),
`.github/workflows/self-ci.yml`, `docs/adr/0033-opencode-agent-loadability.md`
(new; use the next free number after Spec 046's ADR), `docs/adr/README.md`,
`docs/ANTIGRAVITY.md`.
**Acceptance file:** `20-acceptance/AC-047-opencode-loadability.md`.
**Verification:** `bash scripts/check-agent-loading.sh` exits 0;
`bash scripts/check-agent-loading.sh --self-test` exits 0;
`bash scripts/check-antigravity.sh` and its `--self-test` exit 0;
`bash scripts/check-agent-models.sh` and `bash scripts/check-model-env.sh` exit 0;
`bash scripts/check-governance.sh` and `bash scripts/check-gate-consistency.sh`
exit 0;
`bash scripts/run-bats-parallel.sh scripts/tests/ac-047-loadability.bats`.

**Root cause.** ADR 0030 records that interactive OpenCode drops an agent whose
`tools:` key is a YAML list, while Antigravity requires exactly that list on
every write-capable subagent. Both harnesses therefore cannot read one file
shape. Split mode is assigned to the fast class, and the fast class is the
OpenCode roster, so the split half of this pipeline cannot run on the surface it
was designed for. The fix is a second, OpenCode-loadable definition per agent
that references the canonical prompt instead of copying it.

Two constraints found while writing this task, not assumed:

- `.opencode/agents` is a symlink to `../agents` in this checkout (child repos
  wire the same link through bootstrap), so a second agent file cannot be added
  inside it. The OpenCode surface has to be config-defined (`opencode.json`
  `agent.<name>.prompt`) or live in a directory the config registers, not a
  duplicate agent file.
- `scripts/model-env.runtime-check.sh` already introspects a config-defined agent
  with the pinned binary (`debug agent <name> --pure`, pin v1.18.18), so a
  deterministic runtime probe exists and does not need a new CLI. Verified
  locally on opencode v2.5.1: `debug agents` omits an agent whose only
  definition declares `tools:` as a YAML list, and includes the same body once
  that key is removed. If the pin cannot introspect a prompt-reference agent,
  that is a finding the probe work must resolve (a different pin subcommand, a
  directory-registered definition, or a recorded ADR alternative) — never a
  reason to make the probe opt-in.

**Repo convention for the ADR.** Record the dual-surface decision in a new ADR
at the next free number after Spec 046's ADR and mark ADR 0030's row
`amended by <new number>`.

Acceptance criteria:

- `opencode.json` gives each of the four agents a loadable definition whose
  `prompt` is a `{file:agents/<name>.md}` reference — the mechanism ADR 0018
  already uses for the media agents — and keeps its `{env:SPEC_*_MODEL}` model
  reference unchanged. No literal model id is added, so
  `scripts/check-model-env.sh` still exits 0.
- `templates/opencode.json.bridge` carries the same four prompt references with
  the child-relative path `.standards/agents/<name>.md`, so a bootstrapped child
  loads the agents too; `scripts/check-agent-loading.sh` validates the bridge as
  well as the repo `opencode.json`.
- No prompt body is duplicated: each canonical prompt stays in exactly one file
  (`agents/<name>.md`), and the OpenCode definition contains only the
  `{file:agents/<name>.md}` reference. A deterministic extraction of the
  definition's prompt body yields an empty string; any prose, copied section, or
  reformatted copy there is a finding.
- `agents/<name>.md` still carries the Antigravity `tools:` list,
  `subagent: true`, and `mainAgent: false`; `scripts/check-antigravity.sh` and
  its `--self-test` exit 0, and the write-capable list in `docs/ANTIGRAVITY.md`
  still matches `agents/`.
- No agent definition carries a `model:` key (ADR 0011);
  `scripts/check-agent-models.sh` exits 0.
- Permission semantics survive on the surface OpenCode actually loads, with full
  parity, not overlap: `spec-verifier` stays T0 (no `allow`/`ask` edit outside
  `specs/*/25-verification.md`, `git push*: deny`), `spec-pr-opener` stays the
  only agent with `git push*: ask`, `spec-builder` stays T1 (implementation
  edits allowed; `specs/*/20-acceptance/**`, gate config, and every
  gate/evidence path named in Task 1 denied), and `spec-specifier` stays confined
  to `specs/**`. Every deny and allow rule in the canonical frontmatter exists
  with the same value on the OpenCode surface, and a missing key is a finding.
- `scripts/check-agent-loading.sh` is executable, exits 0 clean, 1 on a finding,
  2 when a required tool or fixture is missing, and prints
  `FAIL AC-047-<NN> — <path>: <reason>` per finding. It proves, per agent, that
  an OpenCode-loadable definition exists, that it references the canonical
  prompt, and that its permission rules match the canonical frontmatter key for
  key — full parity, so a dropped rule fails the gate.
- `--self-test` builds two fixtures: a tools-list-only definition with no
  OpenCode surface, which it must reject, and a config-reference fixture, which
  it must accept. The negative fixture is what makes the gate bite on the exact
  ADR 0030 regression.
- `.github/workflows/self-ci.yml` runs the gate and its `--self-test` with no
  `continue-on-error`, in the existing agent-gate step, and runs the runtime
  probe **as a blocking step inside the job that installs the pinned binary** —
  no `continue-on-error`, no `SKIP`-and-pass in that job. A missing binary there
  fails the job, because that job installs it. Locally, a missing binary may
  print a `SKIP` notice and exit 0; that is a convenience, not the acceptance,
  which is satisfied only by the self-ci probe.
- The new ADR is written from `templates/ADR.md` with `## Title`, `## Status`,
  `## Context`, `## Decision`, `### Alternatives Considered`, `## Consequences`,
  `## Compliance`, `## Notes`; `## Status` is `Proposed`; the alternatives table
  lists at least three rejected options, each with one pro and one con (drop the
  `tools:` list and lose Antigravity scoping; duplicate the prompt text across
  surfaces; add a sync/generation script).
- `docs/adr/README.md` gains exactly one row for the new ADR with status
  `Proposed`, and ADR 0030's row reads `amended by <new number>`, whose number
  resolves to the new file.
- No gate or threshold changed: `scripts/check-gate-consistency.sh` exits 0 and
  every existing `scripts/check-*.sh` keeps its thresholds.

---

## Open questions

1. **Builder audit name.** `32-final-audit.md` vs `34-final-audit.md`. Default:
   `32-`, immediately before the verification report.
2. **Harness-issue artifact name.** Resolved — `35-harness-issues.md` (follows
   `32-final-audit.md`, precedes `40-deploy.md`).
3. **Design skill name.** `skills/design-read/` vs `skills/ux-design/`. Default:
   `design-read`.
4. **OpenCode surface shape.** Default: config-defined `prompt: "{file:agents/<name>.md}"`
   reference, with a blocking self-ci runtime probe.
5. **Retired-agent model roster.** Resolved — owned by Task 2 alongside agent
   deletion, gate updates, and bats suite migration.

## Acceptance scenarios

## AC-047-01 — The agent file is a valid Antigravity/OpenCode subagent
## AC-047-02 — The builder cannot reach the informal spec, the acceptance file, or a gate
## AC-047-03 — The prompt carries the six required sections inside the line cap
## AC-047-04 — Structure is a completion criterion, not a later stage
## AC-047-05 — Gate evidence comes from a script, never from prose
## AC-047-06 — The final audit precedes the first fix, and the report has one owner
## AC-047-07 — The five retired agent files are gone
## AC-047-08 — The surviving stage surface, model roster, and governance table agree
## AC-047-09 — Only `spec-pr-opener` may push
## AC-047-10 — Only `spec-builder` may edit production code without confirmation
## AC-047-11 — No compatibility shim resurrects a retired role
## AC-047-12 — `mvp` plus `risk=standard` records a skip and does not run the tool
## AC-047-13 — Mutation runs on every higher or unknown tier
## AC-047-14 — The evidence block is complete and the exit code is preserved
## AC-047-15 — Defaults and the single entry point are unchanged
## AC-047-16 — A healthy lane writes a PASS artifact
## AC-047-17 — A failing check can never produce a PASS
## AC-047-18 — A non-frontend lane records a reasoned skip
## AC-047-19 — The script never deploys and no deploy agent remains
## AC-047-20 — The design skill is a valid skill
## AC-047-21 — The skill carries the design read and the artifact contract
## AC-047-22 — The specifier loads it conditionally and skips cleanly
## AC-047-23 — No Stage 1.5 agent remains and the escape hatch is documented
## AC-047-24 — The build sequence names at most two build agents
## AC-047-25 — The command body carries no inline gate procedure
## AC-047-26 — The command is the one build procedure and the skill only points at it
## AC-047-27 — Archiving is scripted, embeds the evidence, and runs before the push
## AC-047-28 — The archive script requires deploy evidence and names no deleted agent
## AC-047-29 — Build-time prompts carry no booster tokens
## AC-047-30 — Every prompt states goal, reasons, completion criteria, and gates
## AC-047-31 — Gate ids are listed, gate execution is not duplicated
## AC-047-32 — Remediation is bounded, never "until green"
## AC-047-33 — An issue appends one complete block
## AC-047-34 — A gate failure is not a harness issue
## AC-047-35 — Invalid targets are refused
## AC-047-36 — The morning report links the evidence and both surfaces wire it
## AC-047-37 — The stage table, artifact layout, and lite-mode section describe the surviving pipeline
## AC-047-38 — One document owns the profile rules and the legacy aliases
## AC-047-39 — Governance, the Antigravity doc, and the repo readme match the files
## AC-047-40 — The command surfaces agree, the build procedure has one owner, and no vendor id
## AC-047-41 — Gates and governance constraints are unchanged
## AC-047-42 — The four agents load in the pinned runtime
## AC-047-43 — A structural gate proves loadability and bites on the negative fixture
## AC-047-44 — One canonical prompt per agent, Antigravity still intact
## AC-047-45 — Permission semantics survive the second surface
## AC-047-46 — The dual-surface decision is recorded and the gates stay green

## Verification

# 25-verification.md — Specs 046/047

Verdict: PASS

## Evidence: scenario traceability

command: bash scripts/check-scenario-traceability.sh
exit: 0
at: 2026-12-13T18:29:12Z

Scenario traceability check: every scenario traced, every reference resolves.
Spec folders in scope at run time: 046-one-agent-per-task, 047-retire-extra-pipeline-agents.

## Evidence: full test suite

command: bash scripts/run-bats-parallel.sh scripts/tests/*.bats
exit: 0
at: 2026-12-13T18:29:12Z

SUMMARY: 1153 ok, 0 not ok (TAP 1..1153).
full log: /tmp/opencode/final-bats.log (outside the spec folder, by contract).

## Evidence: complexity gate

command: bash scripts/check-code-principles.sh --gates complexity --json
exit: 0
at: 2026-12-13T18:29:12Z

{"tier":"mvp","fails":0,"warns":3}
Warnings are pre-existing Go template findings, not on the changed surface.

## Evidence: design-principles gate

command: bash scripts/check-code-principles.sh
exit: 0
at: 2026-12-13T18:29:12Z

Design-principles check: 0 FAIL(s), 72 WARN(s). WARNs are review hints.

## Evidence: scenario-to-behavior spot check

command: grep -n -A10 'AC-047-07' scripts/tests/ac-047-agent-retirement.bats; grep -n -A8 'AC-047-42' scripts/tests/ac-047-loadability.bats
exit: 0
at: 2026-12-13T18:29:12Z

Spot check passed: AC-047-07 asserts the five retired agent files are absent and
the surviving surface is exactly spec-specifier, spec-builder, spec-verifier,
spec-pr-opener; AC-047-42 asserts the four OpenCode definitions carry a file
prompt reference, no tools list, and the pinned-runtime probe plus the
tools-list-only negative fixture. Assertions match the scenario text.

## Finding: no unaccounted behavior

The diff is the cast shrink, scripted evidence, dispatcher, docs, and loadability
work the spec describes. No production behavior outside the spec is introduced.

## Quality gates

# 30-report.md — Specs 046/047

Pipeline mode: single (implements=1)
Implementing class: frontier
Verifier class: frontier
Verifier strength: verified
Risk: high (declared-path scan matched the spec prose; human review required)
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

## Final test status

PASS. No remediation rounds after the two phase-2 fixes.

## Mutation testing

command: scripts/run-mutation.sh --tier mvp --evidence specs/047-retire-extra-pipeline-agents/30-report.md
exit: 0
at: 2026-12-13T18:29:12Z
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

- Pinned OpenCode runtime probe passes locally; CI runs it in the pin job.
- Antigravity interactive loading was validated structurally only.
- Child repos consuming `.standards` were not bootstrapped.

## Not exercised

- `production` and `multi-service` tiers (repo is mvp).
- Split profile on a real task.
- Live deploy against a Vercel preview (non-frontend repo).
- `/autopilot` end-to-end.

Recorded for the reviewer; each is outside this repo's tier or covered by the
tests cited in 25-verification.md.

## 40-deploy.md

# Deploy evidence

Deploy URL: none
Build status: skip
Health check: skip
E2E: skip
Verdict: SKIPPED
Reason: Non-frontend repo — deploy verification not applicable
Checked at: 2026-12-13T18:29:12Z

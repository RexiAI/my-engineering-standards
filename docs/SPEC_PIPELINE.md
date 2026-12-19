# Spec Pipeline

A two-agent spec pipeline (ADR 0035) that turns an informal spec into a tested,
gated pull request: `spec-specifier` before the human gate, `spec-builder` after
it, backed by deterministic scripts (`scripts/run-spec-build.sh`, local/design
gates, `scripts/run-mutation.sh`, `scripts/open-spec-pr.sh`,
`scripts/verify-production-deploy.sh`, and `scripts/archive-spec.sh`). You write
stage 0 and review once after stage 1; the rest runs to a draft PR.

This file is the index; each stage's detailed rules live under
`docs/spec-pipeline/` (table below), the cross-cutting rules here. Read the index
sections your stage file names, plus that stage file — not the whole set.

## Stages

| # | Stage | Owner | You do |
|---|---|---|---|
| 0 | Informal spec | — (you) | Write `specs/NNN-slug/00-informal.md` in your own words |
| 1 | Specifier | `spec-specifier` (LLM) | Nothing yet — review the output |
| — | **Human gate** | — | Read `10-tasks.md` + `20-acceptance/` + `15-design.md` (if present). Fix or approve. |
| 2 | Builder + local gates | `spec-builder` (LLM) + `scripts/run-spec-build.sh` | Nothing — tests, implementation, and structure in one pass, verified by deterministic scripts |
| 5a | Mutation evidence | `scripts/run-mutation.sh` | Nothing — writes the `## Mutation testing` block |
| 5b | Draft PR | `scripts/open-spec-pr.sh --stage 5b` | Nothing — commits, pushes, opens draft PR; only after `30-report.md` is green |
| 5c | Deploy verification | `scripts/verify-production-deploy.sh` | Nothing — waits for the live preview, checks health + E2E, writes `40-deploy.md` |
| 5d | Archive + push | `scripts/open-spec-pr.sh --stage 5d` (`scripts/archive-spec.sh`) | Nothing — archives the spec and pushes `runs.jsonl` |
| — | Output | — | Review the draft PR |

Two commands drive it: `/spec` runs stage 1 (`spec-specifier`) and stops.
`/build` runs `scripts/run-spec-build.sh` (driving `spec-builder`, deterministic
gates, and `scripts/open-spec-pr.sh`) to open the draft PR.

## Stage files

| Stage | Owner | Stage file |
|---|---|---|
| 1 | `spec-specifier` | `docs/spec-pipeline/specifier.md` |
| 2 | `spec-builder` | `docs/spec-pipeline/builder.md` |
| 5a | Mutation evidence (script) | `docs/spec-pipeline/mutation-runner.md` |
| 5b / 5d | `scripts/open-spec-pr.sh` (script) | `docs/spec-pipeline/pr-opener.md` |
| 5c | Deploy verification (script) | `docs/spec-pipeline/deployer.md` |

Shared files; read one only when your stage file says "Must read" it:

- `docs/spec-pipeline/audit-contract.md` — audit contract, evidence blocks,
  definition of done.
- `docs/spec-pipeline/post-pr-loops.md` — post-PR CI loop, production deploy
  verification.
- `docs/spec-pipeline/model-config.md` — model configuration, PR review wiring.
- `docs/spec-pipeline/goal-contract.md` — measurable-goal contract (`12-goal.md`) rules.
- `docs/spec-pipeline/typed-judgment.md` — typed-judgment layer.

## Artifact layout

```
specs/NNN-slug/                          ← PR branch only, gone on main
  00-informal.md        you write this, and only this
  10-tasks.md           specifier: numbered tasks, acceptance criteria
  12-goal.md            optional Stage 1 goal contract (measurable-goal specs only)
  15-design.md          specifier (design read): design read, dial values, per-task directives (UI-surface specs only)
  20-acceptance/
    AC-NNN-name.md      specifier: Given/When/Then scenarios, one file per task
  50-attempts/          Stage 2 attempt-record folder (one markdown file per attempt)
  25-verification.md    verifier (split) or builder (single): independent re-check results, PASS/FAIL verdict
  30-report.md          builder: gate results, final test status, remediation record; the ## Mutation testing block is appended by scripts/run-mutation.sh
  32-final-audit.md     builder: ## Incomplete, ## Assumed without checking, ## Not exercised
  35-harness-issues.md  unattended runs: Kind/Task/At/Detail blocks from scripts/record-harness-issue.sh
  40-deploy.md          deploy script: deploy URL, build status, health check, E2E verdict, verdict (frontend lanes; a recorded skip otherwise)

docs/changes/NNN-slug.md                 ← long-lived, on main, written by stage 5d via archive-spec.sh
```

`NNN` is a zero-padded 3-digit sequence, e.g. `001-discount-system`.

## Stop-and-Ask decision matrix

This matrix is authoritative for every pipeline agent: each agent resolves the
listed conditions per the matrix, never by improvisation.

| Condition | Deterministic action |
|---|---|
| Working tree dirty | STOP and report; never stash or auto-commit |
| Repo not found after discovery (wrong directory, `.standards/` submodule missing) | Ask for the absolute path once; never scaffold (no `git init`, no submodule creation) unprompted |
| Spec artifacts not found (`/build` without `10-tasks.md` / `20-acceptance/`) | Tell the user to run `/spec` first; never create the artifacts yourself |
| Project type ambiguous (language stack / conformance tier undetectable) | Defer to the harness default (`mvp` tier; language per `language-specific/<lang>/SKILL.md`); ask only if interactive and unconfirmed |
| Version bump / git tag not requested | Off by default; never infer from SemVer or the diff; never create git tags — CI (Semantic Release) owns versioning |
| A design gate blocks (complexity ≤6, `check-code-principles.sh` FAIL, mutation below threshold) | Fix the code, never the threshold — gate config is off-limits to agents |
| Design gate WARN (not FAIL) | Record in the report; do not stop; flag to the Architect |
| Out-of-scope finding | Record it (Verifier: `25-verification.md`); do not fix; propose a follow-up spec |
| Acceptance criteria ambiguous | Resolve before delegating implementation — stop and ask one specific question |
| Verifier verdict FAIL | STOP the pipeline; relay the report; do not run stage-5 agents; do not fix it yourself |
| Deploy verification fails | Route per fix-routing rule; on ambiguous failure, STOP and escalate to human; never guess |
| PR Opener precondition fails (branch not `spec/NNN-slug`, or `30-report.md` missing/not green) | STOP; commit nothing, push nothing |

## Autopilot mode

Autopilot turns every "stop and ask" in this document into "choose the
documented default, record it, continue". Stops stay stops and the never-list
stays never. It is off by default; non-autopilot behavior is unchanged.

**Trigger.** An invocation is autopilot when any single argument is the literal
token `autopilot` (case-insensitive), or when `SPEC_AUTOPILOT=1` — the literal
string `1` is the only truthy value. The `/autopilot` command turns it on
explicitly for a queue run. Detection is delegated to
`scripts/autopilot-trigger.sh`; commands and agents must not re-implement the
match, and there is no `--autopilot` flag.

**No questions.** In autopilot, no stage calls the question tool, emits
`BLOCKED — <question>` as a stop, or waits for human input. Every ask row below
becomes: choose the documented default, record it, continue.

| Condition | Autopilot disposition |
|---|---|
| Working tree dirty | Continue only if every dirty path is inside the current spec folder, else STOP |
| Repo not found after discovery (wrong directory, `.standards/` submodule missing) | Use the current working directory when it is a git work tree, else STOP |
| Spec artifacts not found (`/build` without `10-tasks.md` / `20-acceptance/`) | If `00-informal.md` exists, run stage 1 and continue, else STOP |
| Project type ambiguous (language stack / conformance tier undetectable) | Choose `mvp` and the detected language, record the decision, continue |
| Version bump / git tag not requested | Never, unchanged — CI (Semantic Release) owns versioning |
| A design gate blocks (complexity ≤6, `check-code-principles.sh` FAIL, mutation below threshold) | Fix the code, never the threshold, unchanged |
| Design gate WARN (not FAIL) | Record it, unchanged |
| Out-of-scope finding | Record it and propose a follow-up spec, unchanged |
| Acceptance criteria ambiguous | Choose the most conservative reversible option, record it, continue |
| Verifier verdict FAIL | Bounded 3-cycle remediation, then STOP |
| Deploy verification fails | Bounded 3 attempts, then STOP |
| PR Opener precondition fails (branch not `spec/NNN-slug`, or `30-report.md` missing/not green) | Create `spec/NNN-slug` from current HEAD if the branch is the only failure; never push `main`; STOP if the report is not green |

### Hard stops

These are the only stops autopilot keeps. Autopilot never converts a hard stop into a guess:

1. dirty tree outside the current spec folder
2. no repo / no `00-informal.md` / no way to establish requirements
3. phase-1 or phase-2 budget exhausted
4. deploy failure after 3 attempts
5. `30-report.md` missing or not green at PR time
6. any never-list action

### Never-list

These are refusals, not decisions — autopilot never resolves them by choosing:

- no merge
- no git tag
- no push to `main`/`master`
- no force-push
- no branch deletion
- no gate-threshold change
- no secret creation/rotation
- no writes outside the target repo
- no `git init`/submodule scaffolding

### Recording decisions

Each resolved ask gets one entry in `specs/NNN-slug/45-decisions.md` with six
labelled lines: `Condition:`, `Options:`, `Chosen:`, `Why:`, `Reversibility:`,
and `At:` — an ISO-8601 UTC timestamp `YYYY-MM-DDTHH:MM:SSZ`. A run that
resolves nothing writes the single line `No autopilot decisions were required`.
`30-report.md` carries `Autopilot: true` and `Autopilot decisions: N`, where N
is the entry count in `45-decisions.md`. `scripts/autopilot-decisions.sh` is the
deterministic writer for both artifacts.

A queue run writes a morning report — `docs/changes/autopilot-YYYY-MM-DD.md`
when it opened at least one PR, `specs/autopilot-YYYY-MM-DD.md` when it opened
none — with one status block per spec in queue order. `scripts/autopilot-report.sh`
writes it deterministically, even when the queue stops at the first hard stop.
At a hard stop the queue stops; it does not skip to the next slug.

## Lite mode

Superseded by ADR [0035](adr/0035-two-agent-spec-pipeline.md): the two-agent
pipeline always runs `spec-specifier` (Stage 1) and `spec-builder` (Stage 2)
backed by deterministic scripts (`scripts/run-spec-build.sh`, local/design gates,
`scripts/run-mutation.sh`, and `scripts/open-spec-pr.sh`). High risk adds
deterministic gates and mandatory human review, never an extra agent.

## Commit and push carve-out

`AGENTS.md` says never commit or push without explicit instruction. The pipeline is
a narrow, stated exception:

- Only the deterministic PR script (`scripts/open-spec-pr.sh`, ADR 0035) owns
  the T2 commit-and-push carve-out for stage 5b, stage 5d, and Phase 2 repushes.
  No LLM agent holds remote-write authority.
- It may commit, push, and open a **draft** PR, but only:
  - on a branch named `spec/NNN-slug`, never `main`/`master`
  - one conventional commit per task from `10-tasks.md`
  - the tracked, append-only ledger `runs.jsonl` is committed in the stage-5d
    docs/archive commit — never in a task commit, never gitignored, never left
    dirty in the working tree
  - only after `30-report.md` records every configured gate green, including the
    `## Mutation testing` result
- Any gate failure halts the pipeline. Nothing is committed. `30-report.md`
  explains what failed.
- The PR body links `10-tasks.md` and `30-report.md`. CI gates are the reviewer of
  record; you review the diff same as any other PR.

## Remediation budget

Every gate-failure loop in the spec pipeline is bounded. The budget has three
phases, each with its own counter, and each capped at **max 3**. The exact
phrasing `re-run until green is forbidden phrasing`: no gate is ever re-run
"until green" — every re-run is a counted attempt under one of the three
budgets.

**Phase 1 — Pre-PR loop.** The local gates and the design gates, run by
`scripts/run-spec-build.sh` before anything is pushed. On a gate failure the
driver hands the failing gate IDs and evidence back to `spec-builder`, then
re-runs only the failing gates. The Phase 1 budget is **max 3**.

**Phase 2 — Post-PR loop.** The CI gates that run after the push. Its budget
is **max 3**, and its counter is independent of **Phase 1** — a Phase 1
exhaustion does not consume Phase 2 budget or vice versa. On failure,
`scripts/run-spec-build.sh` routes failing check IDs and logs to `spec-builder`
and re-pushes via `scripts/open-spec-pr.sh --stage repush`.

**Phase 3 — deploy-verification loop.** The live-system deploy checks stage 5c
runs after the PR opened (spec 031). Its budget is **max 3** fix-and-redeploy
rounds, and its counter is independent of **Phase 1** and **Phase 2** —
exhaustion of one does not consume another's budget. The mechanics live in
`docs/spec-pipeline/deployer.md`, §Deploy verification loop (phase 3).

Phase ordering is explicit: phase 3 runs only after the phase-2 post-PR
CI loop is green — the two loops never race and phase 3 never starts early. The
finished-spec archive gate (`scripts/check-specs-archived.sh`) is scoped to
merge readiness (non-draft PRs and pushes to `main`), so the draft spec PR's
expected pre-archive state does not deadlock Phase 2 before stage 5d; a ready
PR still cannot merge unarchived.

Exhausting any budget stops the pipeline: the stop emits the failing gate
IDs and the last evidence, and escalates to the human. This is the halt the
"Commit and push carve-out" describes — a gate failure triggers remediation up
to the cap, and only the post-exhaustion stop is the halt that wording means.
Before exhaustion, a gate failure is a re-delegation signal, not a stop.

`30-report.md` records which phase and attempt count each failure was resolved
at, so budget exhaustion is auditable.

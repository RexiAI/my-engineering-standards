# 049 — Two-agent spec pipeline — Tasks

Design: skipped (no UI surface)

Accompanying ADR: `docs/adr/0035-two-agent-spec-pipeline.md`

## Task 1: Retire `spec-pipeline`, `spec-verifier`, and `spec-pr-opener` agents and model roster entries

Remove the three retired LLM agents from the agent surface, runtime config, model roster, and bootstrap/catalog wiring while leaving surviving pipeline and non-pipeline agents untouched.

Acceptance criteria:
- `agents/spec-pipeline.md`, `agents/spec-verifier.md`, and `agents/spec-pr-opener.md` are deleted.
- `agents/spec-specifier.md`, `agents/spec-builder.md`, `agents/pr-review.md`, and `agents/e2e-runner.md` remain present; `agents/pr-review.md` and `agents/e2e-runner.md` are unmodified.
- `opencode.json` (and `templates/opencode.json.bridge` where applicable) removes the `spec-pipeline`, `spec-verifier`, and `spec-pr-opener` entries under `agent`, retaining only `spec-specifier`, `spec-builder`, and `pr-review` with `{env:SPEC_*_MODEL}` references and zero literal model IDs.
- `config/model.local.env.example` and `scripts/model-env.vars.sh` remove `SPEC_VERIFIER_MODEL`, `SPEC_PR_OPENER_MODEL`, and `SPEC_PIPELINE_MODEL`, retaining only `SPEC_SPECIFIER_MODEL`, `SPEC_BUILDER_MODEL`, and `SPEC_PR_REVIEW_MODEL`.
- `scripts/bootstrap.sh` and `scripts/capabilities.tsv` contain no references to `spec-pipeline`, `spec-verifier`, or `spec-pr-opener`.
- `scripts/check-model-env.sh` and `scripts/model-env.selftest.sh` exit `0` against the 3-seat roster.

Acceptance scenarios: `20-acceptance/AC-049-01-retire-agents.md`

---

## Task 2: Implement deterministic PR & archive script (`scripts/open-spec-pr.sh`)

Create `scripts/open-spec-pr.sh` as the sole deterministic owner of the T2 remote-write carve-out (replacing `spec-pr-opener`) for stage 5b, stage 5d, and Phase 2 CI-fix re-pushes, backed by shell self-tests.

Acceptance criteria:
- `scripts/open-spec-pr.sh` is executable (`chmod +x`) and supports `--stage 5b`, `--stage 5d`, `--stage repush`, and `--dry-run`.
- Before any git write or push, the script enforces hard preconditions and exits non-zero with zero commits/pushes if any fail:
  - Current branch must match `spec/<NNN-slug>`; `main`, `master`, and any other branch are refused.
  - `specs/<NNN-slug>/30-report.md` must exist, record every configured gate as green (no `FAIL`/`BLOCK`), and include a green `## Mutation testing` block.
- `--stage 5b` runs `scripts/check-audit-trail.sh <slug>`, creates one conventional commit per task from `10-tasks.md` (never committing `runs.jsonl` in a task commit), pushes `spec/<NNN-slug>` to `origin`, and opens a **draft** PR (`gh pr create --draft`) whose body links `specs/<NNN-slug>/10-tasks.md` and `specs/<NNN-slug>/30-report.md`.
- `--stage 5d` runs `scripts/archive-spec.sh <slug>`, commits the archive (`docs/changes/<NNN-slug>.md`, removal of `specs/<NNN-slug>/`) and `runs.jsonl` together in the docs/archive commit, and pushes `spec/<NNN-slug>`.
- `--stage repush` commits/pushes a Phase 2 fix on `spec/<NNN-slug>` without calling `gh pr create`.
- T3 universal prohibitions are enforced programmatically: `--force`, `-f`, `--force-with-lease`, `--merge`, `--tag`, and `--delete-branch` are rejected with a non-zero exit, and the script never invokes force-push, merge, `git tag`, or branch deletion.
- `--dry-run` evaluates all preconditions and prints the planned commands without mutating git history, remote refs, or GitHub PRs.
- Dedicated shell self-tests (e.g., `scripts/tests/open-spec-pr.bats`) cover `--stage 5b --dry-run`, `--stage 5d`, `--stage repush`, refusing `main`/`master`/non-spec branch, refusing missing/red `30-report.md` or missing mutation evidence, and rejecting T3 flags.

Acceptance scenarios: `20-acceptance/AC-049-02-open-spec-pr-script.md`

---

## Task 3: Implement deterministic build driver (`scripts/run-spec-build.sh`)

Create `scripts/run-spec-build.sh` to replace `spec-pipeline` orchestration for `/build` and `/autopilot`, with pluggable builder/specifier hooks for testability and portability across OpenCode and Antigravity, backed by shell self-tests.

Acceptance criteria:
- `scripts/run-spec-build.sh` is executable (`chmod +x`) and runs stages in deterministic order for `<NNN-slug>`:
  1. `scripts/judgment-preflight.sh` (fail-open unless `JUDGMENT_REQUIRED=1` or `--require-judgment`).
  2. `scripts/autopilot-trigger.sh` (or explicit `--autopilot` / `SPEC_AUTOPILOT=1`) to resolve normal vs autopilot mode.
  3. Confirm `specs/<NNN-slug>/10-tasks.md` and `specs/<NNN-slug>/20-acceptance/` exist. In normal mode, exit non-zero instructing the user to run `/spec` first. In autopilot mode, invoke `spec-specifier` when `00-informal.md` exists and continue; hard-stop if `00-informal.md` is missing.
  4. Invoke `spec-builder` (via pluggable `SPEC_BUILDER_CMD` override or default CLI) and run the deterministic local gates: full test suite, `scripts/check-scenario-traceability.sh --spec <NNN-slug>`, `scripts/check-code-principles.sh`, `scripts/check-no-hardcoded-secrets.sh`, `scripts/check-audit-trail.sh <NNN-slug>`, and `scripts/run-mutation.sh --evidence specs/<NNN-slug>/30-report.md`.
  5. **Phase 1 (local gates)**: on gate failure, pass the failing gate IDs and evidence back to `spec-builder` and re-run failing gates, capped at **max 3** rounds; on the 3rd failure, hard-stop without invoking `scripts/open-spec-pr.sh`.
  6. Invoke `scripts/open-spec-pr.sh --stage 5b <NNN-slug>` once all local gates and mutation evidence are green.
  7. **Phase 2 (post-PR CI)**: check CI status via `gh` (pluggable for tests); on FAIL, route failing check IDs and logs to `spec-builder` and re-push via `scripts/open-spec-pr.sh --stage repush <NNN-slug>`, capped at **max 3** rounds with a counter independent of Phase 1.
  8. **Stage 5c / Phase 3 (deploy)**: run `scripts/verify-production-deploy.sh specs/<NNN-slug>` only after Phase 2 is green; bounded at **max 3** rounds with a counter independent of Phases 1 and 2.
  9. **Stage 5d**: run `scripts/open-spec-pr.sh --stage 5d <NNN-slug>` to archive and push.
- In autopilot mode, resolved asks are recorded via `scripts/autopilot-decisions.sh`, a morning report is generated via `scripts/autopilot-report.sh` (even on hard stop), and a multi-slug queue halts at the first hard stop without skipping to the next slug.
- Dedicated shell self-tests (e.g., `scripts/tests/run-spec-build.bats`) cover the happy path, missing spec artifacts (normal vs autopilot), Phase 1/2/3 independent max-3 caps, phase ordering (Phase 3 never runs before Phase 2 is green), and autopilot decision/report/queue-stop behavior.

Acceptance scenarios: `20-acceptance/AC-049-03-run-spec-build-driver.md`

---

## Task 4: Simplify `/spec`, `/build`, and `/autopilot` commands and Antigravity skills

Update the OpenCode commands (`commands/*.md`) and Antigravity skills (`.agents/skills/*/SKILL.md`) so `/spec` invokes `spec-specifier` directly and `/build` and `/autopilot` delegate to `scripts/run-spec-build.sh` with no references to retired agents or `resolve-pipeline-mode.sh`.

Acceptance criteria:
- `commands/spec.md` removes `agent: spec-pipeline` from frontmatter, runs `scripts/judgment-preflight.sh` and `scripts/autopilot-trigger.sh`, resolves or creates `00-informal.md`, invokes `spec-specifier` directly, and stops at the human review gate when normal mode is active.
- `.agents/skills/spec/SKILL.md` aligns with `commands/spec.md` and contains no references to `spec-pipeline`, `spec-verifier`, or `spec-pr-opener`.
- `commands/build.md` and `.agents/skills/build/SKILL.md` delegate to `scripts/run-spec-build.sh` (and `spec-builder` in harness mode) with zero references to `spec-pipeline`, `spec-verifier`, `spec-pr-opener`, or `scripts/resolve-pipeline-mode.sh`.
- `commands/autopilot.md` and `.agents/skills/autopilot/SKILL.md` preserve the exact empty-arguments usage message `usage: /autopilot <slug> [<slug> ...]`, sequential queue execution, `scripts/autopilot-preflight.sh`, halt-on-first-hard-stop, `scripts/autopilot-decisions.sh`, and `scripts/autopilot-report.sh`, while delegating builds to `scripts/run-spec-build.sh` with zero references to retired agents or `scripts/resolve-pipeline-mode.sh`.

Acceptance scenarios: `20-acceptance/AC-049-04-commands-and-skills.md`

---

## Task 5: Retire split/single capability-resolver machinery and harden `spec-builder`

Remove the obsolete `single`/`split` capability-resolver scripts and config, and lock down `spec-builder`'s edit deny list and prompt for the 2-agent pipeline.

Acceptance criteria:
- `scripts/resolve-pipeline-mode.sh`, `scripts/check-capability-env.sh`, and `config/capability.local.env.example` are deleted (along with their obsolete test files `scripts/tests/resolve-pipeline-mode.bats`, `scripts/tests/ac-039-lite-wiring.bats`, and `scripts/tests/ac-046-capability.bats`, and any `check-capability-env.sh` step in `.github/workflows/self-ci.yml`).
- `docs/spec-pipeline/harness-modes.md` is removed (or replaced per Open Question 1) and no live doc, command, skill, or script references `resolve-pipeline-mode.sh` or `check-capability-env.sh`.
- `spec-builder`'s edit deny list explicitly denies `scripts/open-spec-pr.sh` and `scripts/run-spec-build.sh` in all three enforcement surfaces: `agents/spec-builder.md`, `opencode.json`, and `scripts/antigravity-pretool-guard.sh`.
- `agents/spec-builder.md` removes references to `spec-verifier`, `25-verification.md`, split/solo `Verifier strength`, and `spec-pr-opener` (referencing `scripts/open-spec-pr.sh` as the push/PR owner instead), and stays at or under 120 lines (`scripts/check-agent-line-cap.sh` exits `0`).

Acceptance scenarios: `20-acceptance/AC-049-05-retire-capability-resolver-and-builder-denies.md`

---

## Task 6: Update Governance, Pipeline Docs, ADR index, and Self-CI gates

Bring governance docs, pipeline documentation, ADR records, and all Self-CI checks into full alignment with the 2-agent pipeline so the entire Self-CI suite is green.

Acceptance criteria:
- `docs/GOVERNANCE.md §Trust Tiers` assigns the sole T2 remote-write carve-out to `scripts/open-spec-pr.sh` (a gate-checked script, not an LLM agent) and removes `spec-pipeline`, `spec-verifier`, and `spec-pr-opener` from the agent-to-tier table while retaining `spec-specifier` (T1), `spec-builder` (T1), and non-pipeline agents.
- `docs/SPEC_PIPELINE.md`, `docs/spec-pipeline/*.md` (retiring `docs/spec-pipeline/verifier.md` and updating `docs/spec-pipeline/pr-opener.md` / `builder.md` / `post-pr-loops.md` / `model-config.md`), `AGENTS.md`, `docs/ANTIGRAVITY.md`, and `docs/adr/README.md` (indexing ADR 0035) reflect the 2-agent + deterministic-scripts architecture with zero broken references.
- All core Self-CI gates are updated as needed for the 2-agent roster and exit `0`:
  - `scripts/check-orchestration.sh`
  - `scripts/check-model-env.sh`
  - `scripts/check-antigravity.sh`
  - `scripts/check-agent-line-cap.sh`
  - `scripts/check-skills.sh`
  - `scripts/check-doc-section-refs.sh`
- All governance and pipeline-contract CI checks are updated as needed and exit `0`:
  - `scripts/check-governance.sh`
  - `scripts/check-stop-and-ask-matrix.sh`
  - `scripts/check-remediation-budget.sh`
  - `scripts/check-post-pr-ci-loop.sh`
  - `scripts/check-agent-loading.sh`
  - `scripts/check-agent-evals.sh`

Acceptance scenarios: `20-acceptance/AC-049-06-governance-docs-and-ci-gates.md`

---

## Open Questions (for human review before `/build`)

1. **Retired stage docs (`harness-modes.md`, `verifier.md`, `pr-opener.md`)**: Tasks 5 and 6 assume deleting `docs/spec-pipeline/harness-modes.md` and `docs/spec-pipeline/verifier.md`, and repurposing `docs/spec-pipeline/pr-opener.md` to document `scripts/open-spec-pr.sh` (matching `mutation-runner.md` and `deployer.md`). Confirm if you prefer a different disposition (e.g., keeping a short superseded stub for `harness-modes.md`).
2. **Default builder invocation in `scripts/run-spec-build.sh`**: Task 3 assumes `scripts/run-spec-build.sh` invokes `spec-builder` via a pluggable `SPEC_BUILDER_CMD` hook (for deterministic self-tests and cross-harness portability) and a default CLI invocation when run standalone. Confirm whether Antigravity `/build` should invoke `scripts/run-spec-build.sh` end-to-end with a wrapper command or invoke `spec-builder` via `invoke_subagent` and call `scripts/run-spec-build.sh` for the gate/PR/loop phases.

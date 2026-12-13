# Retired pipeline agents and where their test coverage went

Spec 047 retires five pipeline agents — `spec-coder`, `spec-refactorer`,
`spec-mutation-runner`, `spec-deployer`, and `spec-ux` — and folds their work
into `spec-builder`, scripted evidence producers, and the conditional
`skills/design-read/SKILL.md`. This file is the audit trail for the test
surface that moved with them.

Nothing here deletes a gate. Where a test asserted a retired agent file, the
assertion moved to the surviving producer (the builder prompt, the script, or
the stage doc). Where it asserted a role that no longer exists at all, the entry
names the surviving test that now carries the behavior or says why the coverage
was intentionally dropped.

## Impacted suites

The eighteen live-repo suites named by Task 2, plus the two spec-046 lite suites:

- `scripts/tests/model-env.vars.bats`
- `scripts/tests/check-model-env.bats`
- `scripts/tests/ac-031-model-credential-wiring.bats`
- `scripts/tests/ac-031-orchestration-compliance.bats`
- `scripts/tests/ac-031-spec-deployer-agent.bats` (deleted)
- `scripts/tests/ac-031-non-frontend-skip.bats`
- `scripts/tests/ac-031-phase3-budget-routing.bats`
- `scripts/tests/ac-031-pipeline-doc-rewrite.bats`
- `scripts/tests/ac-038-trimmed-agents.bats`
- `scripts/tests/ac-039-lite-mode.bats` (already deleted by spec 046)
- `scripts/tests/ac-039-lite-wiring.bats`
- `scripts/tests/ac-041-doc-section-refs.bats`
- `scripts/tests/ac-041-model-effort.bats`
- `scripts/tests/ac-042-repo-config.bats`
- `scripts/tests/antigravity.bats`
- `scripts/tests/check-pr-review.bats`
- `scripts/tests/check-stop-and-ask-matrix.bats`
- `scripts/tests/judgment-preflight.bats`
- `scripts/tests/typed-judgment-integration.bats`

## Per-suite disposition

### `model-env.vars.bats`

| Retired case | Surviving carrier |
|---|---|
| "the var roster and the agent roster are the same length" (`-ge 9`) | same test, asserts the six-agent roster (`-eq 6`) |
| "`spec-coder` maps to `SPEC_CODER_MODEL`" | "`spec-builder` maps to `SPEC_BUILDER_MODEL`" |

The plus-tier membership test is unchanged and now covers the six-agent roster.

### `check-model-env.bats`

| Retired case | Surviving carrier |
|---|---|
| literal-id fixture named `spec-coder` | same test, fixture agent renamed `spec-builder` |
| bridge-missing-agent fixture used `spec-ux` | same test, fixture omits `spec-pr-opener` |
| bridge-literal fixture used `SPEC_CODER_MODEL` | same test, uses `SPEC_BUILDER_MODEL` |

### `ac-031-model-credential-wiring.bats`

| Retired case | Surviving carrier |
|---|---|
| AC-031-06 asserted `spec-deployer` in `opencode.json` | same scenario asserts the six-agent roster and `spec-builder` |
| AC-031-07 asserted `SPEC_DEPLOYER_MODEL` in the example | same scenario asserts `SPEC_BUILDER_MODEL` |
| unit: roster maps `spec-deployer` | unit: roster maps `spec-builder` |
| unit: bridge carries `spec-deployer` | unit: bridge carries `spec-builder` |

The Vercel credential placeholders (AC-031-08) and the secret gates (AC-031-09,
AC-031-10) are unchanged.

### `ac-031-orchestration-compliance.bats`

| Retired case | Surviving carrier |
|---|---|
| AC-031-56 checked `check-orchestration.sh` with the deploy agent present | same scenario checks the surviving cast and `agents/spec-builder.md` |
| AC-031-57 checked the deploy seat in `opencode.json` | same scenario checks the six-agent roster and `spec-builder` |
| unit: "10-agent roster" model-env selftest | unit: "six-agent roster" model-env selftest |

### `ac-031-spec-deployer-agent.bats` — deleted

Every case in this file had `agents/spec-deployer.md` as its sole subject:
AC-031-01 (frontmatter keys), AC-031-02 (`vercel deploy*` deny), AC-031-03
(informal-spec read deny), AC-031-04 (permitted CLI list), AC-031-05 (refusal
prose), unit (Stop-and-Ask matrix), unit (stage/artifact/e2e delegation), and
unit (gate-config edit deny). **Coverage moved, not dropped:**

- The script contract that replaces the agent is covered by
  `scripts/tests/ac-047-deploy.bats` (Task 4): it writes `40-deploy.md`, never
  deploys, and a non-2xx health or failing E2E never yields `Verdict: PASS`.
- The refusal and fix-routing prose survives in
  `docs/spec-pipeline/deployer.md` and is asserted by
  `ac-031-non-frontend-skip.bats` and `ac-031-phase3-budget-routing.bats`.
- The frontmatter rules themselves are not carried: an evidence producer with no
  writes has no permission surface to assert. That is an intentional drop, not
  uncovered behavior.

### `ac-031-non-frontend-skip.bats`

The suite's `AGENT` target moved from `agents/spec-deployer.md` to
`docs/spec-pipeline/deployer.md`.

| Retired case | Surviving carrier |
|---|---|
| AC-031-42 agent writes a SKIPPED verdict | same scenario asserts the non-frontend procedure in `deployer.md` |
| AC-031-45..47, AC-031-49 asserted agent prose | same scenarios assert the procedure prose |
| AC-031-48 routed an E2E failure to `spec-coder` | same scenario routes it to `spec-builder` |

AC-031-43 (audit-trail skip reason) and AC-031-44 (GHCR path independence) are
unchanged.

### `ac-031-phase3-budget-routing.bats`

| Retired case | Surviving carrier |
|---|---|
| AC-031-30 routed to `spec-coder` | same scenario routes to `spec-builder` |
| AC-031-31 `spec-deployer` retries itself | same scenario: the verification re-runs itself |
| AC-031-32 routed to `spec-refactorer` | same scenario routes to `spec-builder` |
| AC-031-35 asserted the deploy agent refuses `vercel deploy` | same scenario asserts the procedure in `deployer.md` |

The budget scenarios (AC-031-28, 29, 33, 34, 36) are unchanged.

### `ac-031-pipeline-doc-rewrite.bats`

No case targeted a retired agent file; every case targets `docs/SPEC_PIPELINE.md`.
The file is retained unchanged in phase 2A. Its stage-table rows still name the
retired seats because the docs reconciliation that rewrites that table is the
later phase (spec 047 Task 9); the suite is green because the doc is unchanged,
and it must be updated in the same edit as that table.

### `ac-038-trimmed-agents.bats`

| Retired case | Surviving carrier |
|---|---|
| `TRIMMED` set listed `spec-ux`, `spec-deployer` | set is the five surviving prompts |
| stage-doc loop included the retired agents | loop covers the surviving prompts whose stage docs exist |
| extracted-procedure table cited `ux.md` headings | still cited until `docs/spec-pipeline/ux.md` becomes the Task 5 pointer; the design detail then lives in `skills/design-read/references/ux.md` |
| read-cost budget test | unchanged assertion; its failure on this branch predates spec 047 (the spec-046 §Lite mode addition pushed two stage reads over the fixed 50% budget) and is recorded, not hidden |

### `ac-039-lite-mode.bats` — deleted by spec 046

Already retired before this spec: its table cases moved into
`scripts/tests/resolve-pipeline-mode.bats` (spec 046 Task 3). No spec-047 change
is required, and no case from it is unaccounted for.

### `ac-039-lite-wiring.bats`

No case asserts a retired agent file. The suite asserts the resolver and the
harness docs; the one agent/command grep bans a `frontier` class mapping, which
the surviving surface still satisfies. Retained unchanged.

### `ac-041-doc-section-refs.bats`

| Retired case | Surviving carrier |
|---|---|
| AC-041-01 read `agents/spec-coder.md` | same scenario reads `docs/spec-pipeline/builder.md` |
| AC-041-02 read `agents/spec-refactorer.md` | same scenario asserts the builder doc's `§Design Principles` and complexity rule |

### `ac-041-model-effort.bats`

| Retired case | Surviving carrier |
|---|---|
| AC-041-45 listed the deploy/mutation seats | same scenario lists `spec-builder`, `spec-pr-opener`, `spec-pipeline` |
| AC-041-49 pinned the pre-047 bytes of both config files | same scenario asserts the decision is documented, not shipped; the bytes legitimately change in this spec |

AC-041-46..48 are unchanged.

### `ac-042-repo-config.bats`

| Retired case | Surviving carrier |
|---|---|
| AC-042-11-01 expected the ten-agent set | same scenario expects the six-agent set |

### `antigravity.bats`

| Retired case | Surviving carrier |
|---|---|
| bootstrap fixture checked `spec-coder.md` through the symlink | same test checks `spec-builder.md` |

### `check-pr-review.bats` and `check-pr-review.selftest.sh`

| Retired case | Surviving carrier |
|---|---|
| the fixture seeded the eight old spec agents | seeds the five surviving agents |
| the undocumented-change fixture mutated `spec-ux.md` | mutates `spec-builder.md` |

The guard's semantic cases (change without an ADR fails, documented change
passes, unresolvable base fails loudly, non-PR event skips) are unchanged.

### `check-stop-and-ask-matrix.bats`

| Retired case | Surviving carrier |
|---|---|
| the autopilot question fixture appended to `spec-coder.md` | appends to `spec-builder.md` and asserts the same FAIL |

### `judgment-preflight.bats`

| Retired case | Surviving carrier |
|---|---|
| AC-034-20..23 read `agents/spec-ux.md` | the same scenarios read `docs/spec-pipeline/ux.md`, which carries the applicability contract verbatim until Task 5 moves the detail into the design skill |
| AC-034-32's positive contract | unchanged, re-pointed at the same doc |

### `typed-judgment-integration.bats`

| Retired case | Surviving carrier |
|---|---|
| AC-028-32..39, AC-028-32b read `agents/spec-ux.md` | the same scenarios read `docs/spec-pipeline/ux.md` (Task 5 then points them at `skills/design-read/SKILL.md`) |
| AC-028-37 asserted a `permission` block | same scenario asserts the procedure calls `scripts/typed-judgment.sh`; an agent with no permission surface has no block to assert |
| AC-029-21's cross-suite count assertion | updated with the spec list it already tracks |
| AC-029-74's delta list named `agents/spec-ux.md` | names `docs/spec-pipeline/ux.md` |

## Gates and scripts updated with the retirement

- `scripts/check-governance.sh` — agent list is the surviving cast, and the
  builder deny-list assertion is new.
- `scripts/check-antigravity.sh` — the `--self-test` model-pin case mutates
  `agents/spec-builder.md`.
- `scripts/check-stop-and-ask-matrix.sh` — agent list is the surviving cast.
- `scripts/check-remediation-budget.sh` — the re-fix and report assertions read
  `agents/spec-builder.md`.
- `scripts/check-post-pr-ci-loop.sh` — the fixer assertions read
  `agents/spec-builder.md`; the dispatcher's named scripts must resolve.
- `scripts/check-pr-review.sh` / `.selftest.sh` — `SPEC_AGENTS` is the surviving
  cast.
- `scripts/check-agent-doc-duplication.selftest.sh` — assertions match the
  four-agent pipeline.
- `scripts/model-env.selftest.sh` / `model-env.runtime-check.sh` — fixture
  rosters are the six agents; the override case keys on `spec-pr-opener`.

No gate threshold changed: complexity stays ≤6, mutation stays 80, remediation
stays max 3 per phase.

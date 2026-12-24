# 056-spec-pr-completeness

> Spec pipeline archive. Original source: `specs/056-spec-pr-completeness/` (deleted by this script).
> Archived: 2026-12-24

## Original ask

# 056 — A spec PR can never look finished while the pipeline is incomplete

## Incident (2026-12-24, PR #149)
Spec 055 ran through `/spec <slug> autopilot` inside opencode. The run hit its
outer 40-minute timeout after stage 5b (draft PR opened) and before stage 5c
(`40-deploy.md`) and 5d (archive). Result:

- The draft PR showed green CI: `Check finished specs are archived` is skipped on
  draft PRs by design (`.github/workflows/self-ci.yml`).
- The operator (an agent) reported the PR as ready after reading 2 of 3 checks;
  the third was still running.
- When the human marked it ready, `Validate` failed:
  `055-... is finished (has 30-report.md) but not archived`.
- Recovery needed two manual commands nobody documented as a pair:
  `verify-production-deploy.sh specs/<slug>` then `open-spec-pr.sh --stage 5d <slug>`.

## What to change

1. **Resume.** `scripts/run-spec-build.sh --resume <slug>`: when a spec branch already
   has an open PR and `30-report.md` is green but stage 5c and/or 5d did not run
   (no `40-deploy.md`, or no `docs/changes/<slug>.md`), run only the missing stages
   (5c, then 5d) and stop. Idempotent: if both are done, print that and exit 0.
   Never re-run stages 1–5b on resume.

2. **Visible on drafts.** In `self-ci.yml`, on draft PRs run `check-specs-archived.sh`
   in report mode: it must not fail the job, but it must emit a GitHub `::warning::`
   annotation naming each finished-but-unarchived spec and the exact recovery
   command (`scripts/run-spec-build.sh --resume <slug>`). Ready PRs and pushes to
   main keep failing exactly as today.

3. **Stop message.** When `run-spec-build.sh` stops (any reason) after stage 5b,
   its final stderr line names the resume command.

4. **Operator rule.** In `AGENTS.md` (General Rules) and `docs/spec-pipeline/pr-opener.md`:
   a spec PR is reported ready only when (a) `docs/changes/<slug>.md` exists on the
   branch and (b) `gh pr checks <n> --watch` has finished with every check passing.
   Reporting from a partial check list is forbidden.

## Acceptance
- bats: resume runs only 5c+5d when they are missing (stubbed via SPEC_DEPLOY_CMD /
  SPEC_PR_CMD), runs nothing when both exist, refuses when 30-report.md is missing
  or not green.
- bats: report mode exits 0 and prints a `::warning::` with the resume command;
  default mode still exits 1 for the same tree.
- bats: a stop after 5b prints the resume command.
- Docs grep tests for the operator rule in both files.
- Existing suites stay green. Keep the diff under 400 changed lines excluding spec files.

## Tasks

# 056 — Spec PR completeness: tasks

Design: skipped (no UI surface)

Goal contract: none (no yes/no verifier command; SDD).

Autopilot decisions: see `45-decisions.md` (5 entries).

## Task 1 — `run-spec-build.sh --resume <slug>`
- `scripts/run-spec-build.sh` accepts `--resume <slug>` (usage line updated).
- Resume refuses (exit 1, stderr names reason) when `specs/<slug>/30-report.md` is missing or not green. Green = the rule `open-spec-pr.sh` enforces: exists, non-empty, no `FAIL`/`BLOCK` verdict, `## Mutation testing` block present without `FAIL`/`BLOCK`.
- Resume refuses (exit 1) when `specs/<slug>/40-deploy.md` has a line-start `Verdict: ESCALATED`; 5d is not invoked.
- Stage 5c is "done" iff `specs/<slug>/40-deploy.md` exists; stage 5d is "done" iff `docs/changes/<slug>.md` exists.
- When 5c not done: invoke `$SPEC_DEPLOY_CMD` (default `verify-production-deploy.sh`) for the spec, then 5d via `$SPEC_PR_CMD --stage 5d <slug>`.
- When only 5d not done: invoke only `$SPEC_PR_CMD --stage 5d <slug>`.
- When both done: invoke nothing, print a line containing `already complete`, exit 0.
- Resume never invokes the specifier, builder, local gates, mutation, `--stage 5b`, or phase-2 CI watch.
- Resume does not query `gh` for an open PR (decision 3).

## Task 2 — `check-specs-archived.sh --report`
- New `--report` flag: for each finished-but-unarchived spec prints `::warning::` containing the slug and `scripts/run-spec-build.sh --resume <slug>`; exits 0.
- No-flag invocation behaves exactly as today (exit 1 for the same tree).
- Spec-031 ESCALATED exception unchanged in both modes.
- `.github/workflows/self-ci.yml`: a draft-PR step runs `./scripts/check-specs-archived.sh --report`; existing strict step and its `if:` (ready PR / push to main) unchanged.

## Task 3 — Resume command on stop after 5b
- When `run-spec-build.sh` stops for any reason after `open-spec-pr.sh --stage 5b` succeeded (phase 2, 5c, 5d, or resume-mode failure), its final stderr line is `Resume with: scripts/run-spec-build.sh --resume <slug>`.
- Stops before 5b succeeded do not print that line.

## Task 4 — Operator rule in docs
- `AGENTS.md` §General Rules and `docs/spec-pipeline/pr-opener.md` each state: a spec PR is reported ready only when `docs/changes/<slug>.md` exists on the branch and `gh pr checks <n> --watch` finished with every check passing; reporting from a partial check list is forbidden.
- Both files contain the literal strings `docs/changes/<slug>.md` and `gh pr checks <n> --watch`.
- `check-orchestration.sh`, `check-doc-section-refs.sh` stay green.

## Constraints
- Tests are bats under `scripts/tests/`, IDs `AC-056-NN` in test names.
- Existing suites stay green. Diff < 400 changed lines excluding `specs/`.

## Open questions
- None blocking; ambiguities resolved in `45-decisions.md`.

## Acceptance scenarios

## AC-056-01 — Both stages missing
## AC-056-02 — Only 5d missing
## AC-056-03 — Both done
## AC-056-04 — 30-report.md missing
## AC-056-05 — 30-report.md not green
## AC-056-06 — Escalated deploy is not archived
## AC-056-07 — Report mode warns and passes
## AC-056-08 — Default mode still fails
## AC-056-09 — Workflow wiring
## AC-056-10 — Stop after 5b names resume command
## AC-056-11 — Stop before 5b does not
## AC-056-12 — AGENTS.md carries the rule
## AC-056-13 — pr-opener.md carries the rule

## Verification

## Evidence: scenario traceability

command: scripts/check-scenario-traceability.sh
exit: 0
at: 2026-12-24T19:28:01Z

Scenario IDs found: 13 live, 802 archived

[0;32mPASS[0m AC-056-01 — traced to a test
[0;32mPASS[0m AC-056-02 — traced to a test
[0;32mPASS[0m AC-056-03 — traced to a test
[0;32mPASS[0m AC-056-04 — traced to a test
[0;32mPASS[0m AC-056-05 — traced to a test
[0;32mPASS[0m AC-056-06 — traced to a test
[0;32mPASS[0m AC-056-07 — traced to a test
[0;32mPASS[0m AC-056-08 — traced to a test
[0;32mPASS[0m AC-056-09 — traced to a test
[0;32mPASS[0m AC-056-10 — traced to a test
[0;32mPASS[0m AC-056-11 — traced to a test
[0;32mPASS[0m AC-056-12 — traced to a test
[0;32mPASS[0m AC-056-13 — traced to a test


[0;32m✔ Scenario traceability check: every scenario traced, every reference resolves.[0m

## Evidence: full test suite

command: bats scripts/tests
exit: 1
at: 2026-12-24T19:35:57Z

1..1521
ok 1 AC-001-01: Harness runs a passing bats test (TAP ok)
ok 2 AC-001-02: Failing bats test fails the target (not ok)
ok 3 AC-001-03: Helper safely sources shared libs (json_escape, json_array)
ok 4 AC-001-04: Missing bats binary yields actionable error via make test-scripts
ok 5 AC-001-05: No secrets in harness or fixtures
ok 6 AC-001-06: CI invokes the harness (self-ci.yml contains make test-scripts or bats scripts/tests)
ok 7 AC-004-05: No speculative generality in scaffold
ok 8 AC-004-06: Complexity threshold stays at ≤6
ok 9 AC-005-05: Mutation and lint wiring referenced
ok 10 AC-005-06: Red-then-green loop documented
ok 11 AC-007-05: Smoke bootstrap Java and Go features from templates
ok 12 AC-007-06: Existing gates still green
ok 13 AC-030-01-01: SKILL.md frontmatter exists with required fields
ok 14 AC-030-01-02: name field is exactly e2e-testing (matches directory)
ok 15 AC-030-01-03: name format valid, lowercase-hyphen, <=64 chars
ok 16 AC-030-01-04: description non-empty and within 1024-char limit
ok 17 AC-030-01-05: body line count within 500-line limit
ok 18 AC-030-01-06: required body sections present
ok 19 AC-030-01-07: version pin 0.17.0 and pre-1.0 instability warning present
ok 20 AC-030-01-08: telemetry opt-out E2E_TELEMETRY_DISABLED mandated
ok 21 AC-030-01-09: act+expect golden rule stated
ok 22 AC-030-01-10: opaque Secret path taught, inline credentials forbidden
ok 23 AC-030-01-11: no literal model or provider ids in SKILL.md
ok 24 AC-030-01-12: no forbidden re-run phrasing in SKILL.md
ok 25 AC-030-02-01: all six reference files exist
ok 26 AC-030-02-02: each reference file is referenced from SKILL.md
ok 27 AC-030-02-03: no nested reference chains between reference files
ok 28 AC-030-02-04: setup.md content coverage
ok 29 AC-030-02-05: writing-tests.md content coverage
ok 30 AC-030-02-06: running-debugging.md content coverage
ok 31 AC-030-02-07: bug-bash.md content coverage
ok 32 AC-030-02-08: ci.md and mobile-rn.md content coverage
ok 33 AC-030-03-01: config example file exists
ok 34 AC-030-03-02: model ids read from process.env, none hardcoded
ok 35 AC-030-03-03: port-0 pattern and shell-less app launch present
ok 36 AC-030-03-04: budgets and cache modes configured
ok 37 AC-030-03-05: telemetry opt-out, tests glob, no .env loading
ok 38 AC-030-04-01: agent frontmatter has required fields
ok 39 AC-030-04-02: permission denies git push and git commit
ok 40 AC-030-04-03: permission denies edits outside allowed paths, .e2e read-only
ok 41 AC-030-04-04: no model key in frontmatter
ok 42 AC-030-04-05: body has required sections for both duties
ok 43 AC-030-04-06: workflow vs agent choice justified
ok 44 AC-030-04-07: ground truth and stopping conditions stated
ok 45 AC-030-04-08: bug-bash bounds, confirmation gate, hygiene
ok 46 AC-030-05-01: docs/TESTING.md agentic E2E section, skill pointer, Playwright preserved
ok 47 AC-030-05-02: AGENTS.md Reading the Standards line added
ok 48 AC-030-05-03: no literal model ids added to docs
ok 49 AC-030-06-01: opencode.json e2e-runner entry uses env reference (conditional)
ok 50 AC-030-06-02: config/model.local.env.example defines the var (conditional)
ok 51 AC-030-06-03: model-env roster updated and check-model-env green (conditional)
ok 52 AC-030-07-01: check-skills.sh exits 0
ok 53 AC-030-07-02: check-orchestration.sh exits 0
ok 54 AC-030-07-03: check-model-env.sh exits 0 and holistic hygiene holds
ok 55 AC-030-01: T1 full suite (scenarios + units) exits 0
ok 56 AC-030-02: T2 full suite (scenarios + units) exits 0
ok 57 AC-030-03: T3 full suite (scenarios + units) exits 0
ok 58 AC-030-04: T4 full suite (scenarios + units) exits 0
ok 59 AC-030-05: T5 full suite (scenarios + units) exits 0
ok 60 AC-030-06: T6 full suite (scenarios + units) exits 0
ok 61 AC-030-07: T7 full suite (scenarios + units) exits 0
ok 62 AC-031-50 — ADR 0008 exists, follows templates/ADR.md structure, and records the four decisions
ok 63 AC-031-51 — ADR 0008 status is Accepted
ok 64 AC-031-52 — ADR index has a 0008 row with title and link to the file
ok 65 unit — docs/adr carries the numbered 0008 file and all ADR files use 4-digit numbers (0008 pinned at spec 031's time)
ok 66 unit — ADR 0010 (--require-deploy gate split) exists, carries every template heading, and is indexed
ok 67 AC-031-22 — archive-spec.sh embeds 40-deploy.md verbatim under its own heading
ok 68 AC-031-23 — archive-spec.sh still refuses without 30-report.md (exit non-zero, not finished)
ok 69 AC-031-24 — check-specs-archived.sh: existing archive without any 40-deploy.md history still passes
ok 70 AC-031-25 — phase-3 budget exhausted (ESCALATED + marker, no archive): exits 0, no false failure
ok 71 unit — the exception needs BOTH a line-start marker and Verdict: ESCALATED
ok 72 AC-031-26 — pre-031 in-flight spec (30-report.md, no 40-deploy.md) still requires archival
ok 73 AC-031-27 — both scripts still key finished-spec detection off 30-report.md
ok 74 AC-047-28 (ordering) — the deploy verdict gate runs after the 30-report gate
ok 75 AC-031-17 — 40-deploy.md evidence format is defined in the audit-contract deploy row
ok 76 AC-031-18 — frontend spec with 30-report.md + non-empty 40-deploy.md exits 0
ok 77 AC-031-19 — non-frontend spec with 40-deploy.md carrying a skip reason exits 0 and accepts it
ok 78 AC-031-20 — FIVE_CHECKS still holds exactly five entries and 40-deploy.md lives in a separate function
ok 79 AC-031-21 — frontend spec with 30-report.md but no 40-deploy.md exits non-zero naming the file (--require-deploy, stage 5d final gate)
ok 80 unit — default run (stage 5b pre-push): frontend spec missing 40-deploy.md exits 0, absence tolerated pre-5c
ok 81 unit — frontend spec with present-but-empty 40-deploy.md still fails under the default run (AC-031-19 guarantee preserved)
ok 82 unit — empty 40-deploy.md fails as empty
ok 83 AC-031-17b — verify-production-deploy.sh writes the contract fields and never deploys
ok 84 AC-031-53 — version-pins table gains Vercel CLI 64.5.0 with source URL and Apache-2.0 licence
ok 85 AC-031-54 — pages-consulted gains a Vercel CLI subsection
ok 86 AC-031-55 — DEPLOYMENT.md gains a Frontend: Vercel section with the required content
ok 87 AC-031-06 — opencode.json carries the builder's env reference, no literal model id
ok 88 AC-031-07 — config/model.local.env.example carries the committed SPEC_BUILDER_MODEL default
ok 89 AC-031-08 — config/agent.local.env.example carries commented Vercel placeholders (angle-bracket convention)
ok 90 AC-031-09 — check-no-hardcoded-secrets.sh exits 0 with the wiring in place
ok 91 AC-031-10 — guard-env.sh still exits 0 (no real env file tracked)
ok 92 unit — the model roster maps spec-builder to SPEC_BUILDER_MODEL
ok 93 unit — the child-bridge template carries the spec-builder env-reference wiring
ok 94 AC-031-42 — non-frontend procedure records 40-deploy.md with SKIPPED verdict and the skip reason
ok 95 AC-031-43 — non-frontend 40-deploy.md with SKIPPED never fails the deploy gate
ok 96 AC-031-44 — GHCR container path is untouched: ci-nextjs.yml still pushes ghcr.io and the Vercel lane is a separate file
ok 97 AC-031-45 — preview build timeout records FAIL with the timeout reason and consumes a phase-3 round
ok 98 AC-031-46 — preview build failure records FAIL with the Vercel error classification and build log excerpt
ok 99 AC-031-47 — deploy succeeds but health check fails: FAIL records the response code or timeout
ok 100 AC-031-48 — E2E failure against the live preview URL records FAIL and routes to the builder
ok 101 AC-031-49 — no Vercel project linked: SKIPPED with the manual-setup reason, pipeline does not fail
ok 102 unit — --require-deploy does not fail a non-frontend repo missing 40-deploy.md (non-frontend behavior is flag-independent)
ok 103 AC-031-56 — check-orchestration.sh exits 0 with spec-builder wired in
ok 104 AC-031-57 — check-model-env.sh exits 0 (six-agent env-reference roster)
ok 105 AC-031-58 — check-audit-trail.sh --selftest still exits 0 after the 40-deploy extension
ok 106 AC-031-59 — check-no-hardcoded-secrets.sh exits 0 over the scanned tree
ok 107 AC-031-60 — guard-env.sh exits 0 (config/agent.local.env not tracked)
ok 108 unit — model-env selftest stays green with the six-agent roster
ok 109 AC-031-28 — phase-3 counter is its own max-3 budget, independent of phase 1 and phase 2
ok 110 AC-031-29 — 3rd failure stops the pipeline before 5d, relays 40-deploy.md evidence verbatim, escalates
ok 111 AC-031-30 — E2E runner non-zero routes to the builder
ok 112 AC-031-31 — Vercel configuration-classified error re-runs the verification
ok 113 AC-031-32 — structural/complexity gate failure routes to the builder
ok 114 AC-031-33 — ambiguous BUILD_FAILED with no clear diagnostic escalates to the human, no invented heuristic
ok 115 AC-031-34 — Stop-and-Ask matrix has the deploy row with the fix-routing action
ok 116 AC-031-35 — the deploy procedure refuses vercel deploy and records the refusal in 40-deploy.md
ok 117 AC-031-36 — phase 3 does not start on a phase-2 FAIL verdict
ok 118 AC-031-11 — stage table lists 5a, 5b (draft PR), 5c script, 5d archive + push
ok 119 AC-031-12 — artifact layout lists 40-deploy.md with its deploy-evidence purpose
ok 120 AC-031-13 — definition of done requires 40-deploy.md present with verdict or skip reason
ok 121 AC-031-14 — commit-and-push carve-out names stage 5d explicitly alongside 5b
ok 122 AC-031-15 — pipeline-finishes sentence names 5d (the Archiver) as the final act, not 5b
ok 123 AC-031-16 — phase ordering: phase-3 deploy verification runs only after phase-2 CI is green, never racing
ok 124 unit — archive section reassigns archive-spec.sh from 5b to 5d
ok 125 AC-031-37 — post-merge verification queries the Vercel API for the merged commit, runs the health check, records the result
ok 126 AC-031-38 — production deployment not found for the commit: skip with reason, exit 0
ok 127 AC-031-39 — repo with no Vercel project: skip with reason, exit 0
ok 128 AC-031-40 — missing or invalid VERCEL_TOKEN: record failure with the auth error, exit non-zero (not a skip)
ok 129 AC-031-41 — Vercel Git integration not connected: skip with reason, exit 0
ok 130 unit — missing commit sha and missing sha fallback is a usage error (exit 2)
ok 131 unit — health check failure records FAIL and exits non-zero
ok 132 unit — post-merge workflow template exists, calls the verify script, and is main-push scoped
ok 133 unit — SPEC_PIPELINE.md carries the production-verification section (rewritten after-merge contract)
ok 134 AC-035-01: non-git candidates are skipped and the run exits 0
ok 135 AC-035-02: a git repo without .gitmodules is skipped
ok 136 AC-035-03: a repo declaring no .standards submodule is skipped
ok 137 AC-035-04: a repo declaring .standards is eligible and reaches the update step
ok 138 AC-035-05: an uninitialized .standards submodule is skipped with a hint
ok 139 AC-035-06: a moved pointer is updated and committed in a single chore commit
ok 140 AC-035-07: an already-latest pointer produces no commit
ok 141 AC-035-08: --parent-dir scans one level and selects only .standards repos
ok 142 AC-035-09: the default parent is the standards repo's own parent, not the cwd
ok 143 AC-035-10: explicit path arguments disable additional discovery
ok 144 AC-035-11: repo-list.txt is read when no higher-precedence input is given
ok 145 AC-035-12: --auto stays cwd-relative
ok 146 AC-035-13: a dirty child is skipped and left untouched
ok 147 AC-035-14: a diverged local branch is skipped like a dirty tree
ok 148 AC-035-15: default mode branches, commits, pushes, and opens a PR without touching main
ok 149 AC-035-16: a re-run reuses the existing branch and open PR
ok 150 AC-035-17: --local commits on the current branch and never pushes
ok 151 AC-035-18: a .standards submodule without a remote fails the child
ok 152 AC-035-19: non-GitHub remote or missing gh fails in default mode
ok 153 AC-035-20: an unreachable .standards remote is a recorded fetch failure
ok 154 AC-035-21: a mixed run reports both outcomes and exits 1
ok 155 AC-035-22: zero eligible children is a success
ok 156 AC-035-23: --parent-dir naming a non-existent path or a file is a usage error
ok 157 AC-035-24: --dry-run prints the plan and mutates nothing
ok 158 AC-035-25: --dry-run makes no network calls to an unreachable remote
ok 159 AC-035-26: the suite is hermetic and the README no longer lists the script as uncharacterized
ok 160 update-submodules: --help documents --parent-dir, --auto, --local and --dry-run
ok 161 update-submodules: an unknown flag is a usage error
ok 162 update-submodules: --parent-dir without a value is a usage error
ok 163 update-submodules: --local needs no gh on PATH
ok 164 update-submodules: a staged-but-uncommitted change also counts as dirty
ok 165 update-submodules: a master default branch is the PR base
ok 166 update-submodules: a push failure is a recorded per-child failure
ok 167 update-submodules: a gh pr create failure is a recorded per-child failure
ok 168 AC-036-01-01: selftest scenario passes
ok 169 AC-036-01-02: selftest scenario passes
ok 170 AC-036-01-03: selftest scenario passes
ok 171 AC-036-01-04: selftest scenario passes
ok 172 AC-036-01-05: selftest scenario passes
ok 173 AC-036-01-06: selftest scenario passes
ok 174 AC-036-01-07: selftest scenario passes
ok 175 AC-036-01-08: selftest scenario passes
ok 176 AC-036-02-01: selftest scenario passes
ok 177 AC-036-02-02: selftest scenario passes
ok 178 AC-036-02-03: selftest scenario passes
ok 179 AC-036-03-01: selftest scenario passes
ok 180 AC-036-03-02: selftest scenario passes
ok 181 AC-036-03-03: selftest scenario passes
ok 182 AC-036-03-04: selftest scenario passes
ok 183 AC-036-03-05: selftest scenario passes
ok 184 AC-036-03-06: selftest scenario passes
ok 185 AC-036-03-07: selftest scenario passes
ok 186 AC-036-03-08: selftest scenario passes
ok 187 AC-036-03-09: selftest scenario passes
ok 188 AC-036-04-01: selftest scenario passes
ok 189 AC-036-04-02: selftest scenario passes
ok 190 AC-036-04-03: selftest scenario passes
ok 191 AC-036-unit: selftest exits 0 overall
ok 192 AC-037-01-01: index keeps the cross-cutting sections
ok 193 AC-037-01-02: Stop-and-Ask table rows are byte-identical to the base commit
ok 194 AC-037-01-03: index length is at most 250 lines
ok 195 AC-037-01-04: every stage-file path in the Stage files table exists
ok 196 unit: index keeps the stage table rows 5a-5d
ok 197 AC-037-04-01: the split tree passes check-orchestration
ok 198 AC-037-04-02: a missing docs/spec-pipeline path is reported and exits 1
ok 199 AC-037-04-03: a missing §anchor in a stage doc prints file:line and exits 1
ok 200 AC-037-04-04: an index §anchor that exists resolves and exits 0
ok 201 unit: an index §anchor that does not exist is reported
ok 202 unit: a heading that is a prefix of another word does not resolve
ok 203 AC-037-05-01: every stage reads at most 50% and the script exits 0
ok 204 AC-037-05-02: a stage over the budget exits 1 and is named
ok 205 AC-037-05-03: a stage at exactly 50% of the baseline passes
ok 206 unit: a shared file named in a Must read block is counted
ok 207 unit: a missing index is a tooling failure, not a silent pass
ok 208 AC-037-03-01: moved-section references are repointed to the new file
ok 209 AC-037-03-02: index-section references keep the index path
ok 210 AC-037-03-03: each stage agent reads its own stage file plus named index sections
ok 211 unit: the index stage-file table maps every stage and deterministic build driver exists
ok 212 unit: no moved section is still linked from the AGENTS.md one-liner
ok 213 AC-037-02-01: one file per stage agent under docs/spec-pipeline/
ok 214 AC-037-02-02: every original top-level section lands in exactly one file
ok 215 AC-037-02-03: named sections live in their owning stage file
ok 216 AC-037-02-04: every stage file points back to the index and names its index sections
ok 217 unit: shared reference files exist and are referenced from a stage file
ok 218 AC-038-02-01 — self-ci runs the agent line-cap check
ok 219 AC-038-02-02 — AGENTS.md documents the line-cap check
ok 220 unit — the wiring is a run step, not an allow-failure step
ok 221 unit — AGENTS.md names the check next to the other structural gates
ok 222 AC-038-04-01 — every gate script the agents cited before the trim is still reachable
ok 223 AC-038-04-02 — the complexity threshold is still 6
ok 224 AC-038-04-02 — the skill line-limit threshold is still 500
ok 225 AC-038-04-02 — the new agent line cap is the spec's 120, not a looser value
ok 226 AC-038-05-01 — check-orchestration, check-skills, and check-agent-line-cap all exit 0
ok 227 unit — a gate named only in frontmatter is not reachable
ok 228 unit — a gate named in the agent body is reachable
ok 229 unit — no agent cites a gate script that does not exist
ok 230 AC-038-01-01 — every agents/spec-*.md within the cap makes the check exit 0
ok 231 AC-038-01-02 — a fixture agent at exactly 120 lines passes
ok 232 AC-038-01-03 — a fixture agent at 121 lines fails and names the path and count
ok 233 AC-038-01-04 — a 500-line non-spec agent is ignored
ok 234 unit — the cap is a single named constant of 120
ok 235 unit — the scan is a glob, so an unlisted spec-*.md over the cap is caught
ok 236 unit — a missing agents/ directory is a tooling failure, not a silent pass
ok 237 unit — usage rejects more than one argument
ok 238 AC-038-03-01 — every formerly over-cap agent is at or under 120 lines
ok 239 AC-038-03-02 — every scripts/ or skills/ path a trimmed agent cites exists
ok 240 unit — each trimmed agent points at the stage doc that now carries its procedure
ok 241 unit — the extracted procedures are headings of the stage doc they moved to
ok 242 unit — each trimmed agent still declares the Stop-and-Ask matrix authoritative
ok 243 unit — the extracted stage docs stay inside each stage's read-cost budget
ok 244 AC-040-01-01: the four agents live in agents-optional/ and not in agents/
ok 245 AC-040-01-02: a bridged child without opt-in exposes no media agent
ok 246 AC-040-01-03: default agents/ and commands/ never name a media agent
ok 247 AC-040-02-01: the global installer copies from agents-optional/
ok 248 AC-040-02-02: --uninstall removes them
ok 249 AC-040-02-03: the media-agents catalog row keeps the --with-media flag
ok 250 AC-040-02-04: a child bootstrapped without the flag carries no media agent
ok 251 AC-040-03-01: ADR 0018 amends the media agent family decision
ok 252 AC-040-03-02: the media family record points forward and the index lists it
ok 253 AC-040-04-01: MEDIA_AGENTS.md documents the opt-in and the relocated paths
ok 254 AC-040-04-02: no stale agents/media path survives in the docs
ok 255 AC-040-04-03: the orchestration and skills gates stay green
ok 256 AC-040-04-04: the media agent bats suite is green against agents-optional/
ok 257 media-agents unit: --with-media writes file-prompt agent entries into opencode.json
ok 258 media-agents unit: --with-media merges into an existing opencode.json and is idempotent
ok 259 media-agents unit: --with-media --dry-run plans opencode.json and writes nothing
ok 260 media-agents unit: --all writes the four entries and --none writes none
ok 261 media-agents unit: an existing non-JSON opencode.json is left untouched and reported
ok 262 AC-041-09 — --run captures the full log and prints only the summary
ok 263 AC-041-10 — a command with no output yields a zero-valued summary
ok 264 AC-041-11 — a failing command keeps its signal lines and its exit status
ok 265 AC-041-12 — exit status other than 1 passes through unchanged
ok 266 AC-041-13 — a missing command exits 127
ok 267 AC-041-14 — at most 50 signal lines are printed
ok 268 AC-041-15 — the 8,192-byte cap stops the signal block
ok 269 AC-041-16 — zero-count lines are not signals
ok 270 AC-041-17 — a log path inside specs/ is refused before the command runs
ok 271 AC-041-18 — --read formats an existing failing log and exits 0
ok 272 AC-041-19 — --read on a missing file is a tooling error
ok 273 AC-041-20 — no mode is a usage error
ok 274 unit — unknown option and --run without -- are usage errors
ok 275 unit — -h prints the header and exits 0
ok 276 unit — a green TAP stream with adversarial titles prints zero signals
ok 277 unit — a real TAP failure is a signal
ok 278 unit — the four interface constants are fixed
ok 279 AC-041-21 — the full-test-suite block records the filtered shape
ok 280 AC-041-22 — the append recipe puts the full log in the evidence file verbatim
ok 281 AC-041-23 — every suite-running stage cites the helper
ok 282 AC-041-24 — the append recipe exists exactly once
ok 283 AC-041-25 — design-principles and complexity lanes are never filtered
ok 284 AC-041-26 — agent caps and orchestration stay green
ok 285 AC-041-50 — one measured row per informal item
ok 286 AC-041-51 — every rejected item carries its reason
ok 287 AC-041-52 — every gate named in the record is green
ok 288 AC-041-53 — no gate script or threshold changed # skip AC-041-53 is scoped to spec 041's branch (current: spec/056-spec-pr-completeness)
ok 289 AC-041-54 — the no-weakening claims are stated, not implied
ok 290 AC-041-01 — the builder stage doc points at the seven named sections, not §Formatting
ok 291 AC-041-02 — the builder stage doc keeps the complexity rules at §Design Principles
ok 292 AC-041-03 — checker passes on the repo tree with one [OK] per scanned file
ok 293 AC-041-04 — a bare whole-file reference is a violation
ok 294 AC-041-05 — an anchor matching no heading is a violation
ok 295 AC-041-06 — an anchor matching two headings is ambiguous and fails
ok 296 AC-041-07 — --cost reports referenced-section bytes only
ok 297 AC-041-08 — a missing conventions doc is a tooling failure, not a pass
ok 298 unit — --cost still exits 0 when a reference violates the check
ok 299 unit — -h prints usage and exits 0
ok 300 unit — a file with no reference is still reported [OK]
ok 301 AC-041-45 — the guidance section names every mechanical stage
ok 302 AC-041-46 — the effort-location finding is recorded
ok 303 AC-041-47 — the verified per-agent lever is recorded
ok 304 AC-041-48 — no model id or provider id appears in the section
ok 305 AC-041-49 — the effort decision is recorded, not shipped as a default
ok 306 AC-041-38 — the full-test-suite block carries Test-run hash immediately after at:
ok 307 AC-041-39 — a tree that changes during the run is recorded, not hidden
ok 308 AC-041-40 — the reuse branch executes no test command
ok 309 AC-041-41 — the re-run branch records its own evidence
ok 310 AC-041-42 — mutation testing is never reused
ok 311 AC-041-43 — the builder never reuses a prior run (verifier retired by ADR 0035)
ok 312 AC-041-44 — a reuse-form report still passes the audit-trail gate
ok 313 AC-041-27 — hash output is one lowercase sha256 line
ok 314 AC-041-28 — the hash is deterministic on an unchanged tree
ok 315 AC-041-29 — a tracked content change changes the hash
ok 316 AC-041-30 — a new untracked file changes the hash
ok 317 AC-041-31 — a new commit changes the hash
ok 318 AC-041-32 — a matching hash authorizes reuse
ok 319 AC-041-33 — a hash mismatch forces a re-run
ok 320 AC-041-34 — no evidence block forces a re-run
ok 321 AC-041-35 — a non-zero recorded exit forces a re-run
ok 322 AC-041-36 — a missing hash line forces a re-run
ok 323 AC-041-37 — usage error and non-repo are tooling errors
ok 324 unit — a deleted tracked file changes the hash
ok 325 unit — recording the hash in the evidence file leaves the fingerprint unchanged (REUSE)
ok 326 unit — a runs.jsonl telemetry append is excluded from the fingerprint
ok 327 unit — the evidence exclusion does not hide a dirty tracked file
ok 328 unit — an unreadable verification file is exit 2 with nothing on stdout
ok 329 unit — --help prints usage and exits 0
ok 330 AC-042-07-01: the tag bullet cites the real document
ok 331 AC-042-07-02: no doubled-extension reference remains
ok 332 AC-042-09-01: the four affected bullets carry the advisory suffix
ok 333 AC-042-09-02: an Enforcement status subsection names the advisory set
ok 334 AC-042-09-03: the advisory table has exactly three rows
ok 335 AC-042-09-04: the subsection states no check exists and that adding one is a new spec
ok 336 AC-042-09-05: no false enforcement claim remains
ok 337 AC-042-08-01: the example branches before committing
ok 338 AC-042-08-02: the example pushes the feature branch with an upstream
ok 339 AC-042-08-03: the example opens a pull request
ok 340 AC-042-08-04: no bare push or push to the default branch remains
ok 341 AC-042-06-01: Java is pinned at 21 with an Oracle authority link
ok 342 AC-042-06-02: Go's pin is the module manifest, not a hardcoded version
ok 343 AC-042-06-03: React Native is pinned at 0.88.1 with its runtime floors
ok 344 AC-042-06-04: existing rows are preserved and the new rows are dated
ok 345 AC-042-11-01: the config stays valid and the model wiring is untouched
ok 346 AC-042-11-02: the denied commands are blocked
ok 347 AC-042-11-03: commit and push are asked, not allowed silently
ok 348 AC-042-11-04: rule order preserves the last-matching-rule contract
ok 349 AC-042-11-05: the block and its ordering rule are documented
ok 350 AC-042-12-01: dotenv variants are ignored
ok 351 AC-042-12-02: committed templates stay trackable
ok 352 AC-042-12-03: gate-run capture dumps are ignored and untracked
ok 353 AC-042-12-04: the telemetry ledger is not swept up
ok 354 AC-042-12-05: the secret gates still pass
ok 355 repo config: pre-existing ignore entries are retained
ok 356 repo config: the permission block declares only the bash category
ok 357 AC-042-01-01: SSRF section requires a default-deny destination allowlist
ok 358 AC-042-01-02: loopback, private, link-local, and metadata ranges are refused
ok 359 AC-042-01-03: DNS rebinding cannot bypass the check
ok 360 AC-042-01-04: redirects are not followed blindly
ok 361 AC-042-02-01: cookie-authenticated state changes require a CSRF token
ok 362 AC-042-02-02: session cookies carry a SameSite policy
ok 363 AC-042-02-03: Origin or Referer is checked against an allowlist
ok 364 AC-042-02-04: bearer-token APIs are distinguished from cookie APIs
ok 365 AC-042-03-01: wildcard origin is never combined with credentials
ok 366 AC-042-03-02: origins come from an exact allowlist, never reflection
ok 367 AC-042-03-03: preflight responses are minimal
ok 368 AC-042-03-04: CORS is not treated as access control
ok 369 AC-042-04-01: only a password-hashing algorithm is used
ok 370 AC-042-04-02: fast general-purpose hashes are forbidden
ok 371 AC-042-04-03: work factors are recorded as minimums
ok 372 AC-042-04-04: verification is constant-time and hashes are upgraded
ok 373 AC-042-05-01: the section is a checklist with one line per check
ok 374 AC-042-05-02: algorithm allowlist, and alg=none is rejected
ok 375 AC-042-05-03: key selection is bound to a trusted JWKS
ok 376 AC-042-05-04: signature is verified first, then time claims
ok 377 AC-042-05-05: audience and issuer are validated; the section closes the block
ok 378 security docs: the security-hardening gate still passes
ok 379 AC-042-10-01: this repo still passes the gate
ok 380 AC-042-10-02: a new guide at exactly 200 lines passes
ok 381 AC-042-10-03: a new guide at 201 lines fails with an actionable message
ok 382 AC-042-10-04: a grandfathered guide at its ceiling passes
ok 383 AC-042-10-05: a grandfathered guide that grows fails
ok 384 AC-042-10-06: skills/ keeps the 500-line warning
ok 385 AC-042-10-07: the documented checklist matches the script
ok 386 AC-043-01: ADR follows the mandated template in order and is Proposed
ok 387 AC-043-02: ADR records the four load-bearing decisions
ok 388 AC-043-03: ADR records rejected alternatives and the out-of-scope list
ok 389 AC-043-04: the ADR is indexed exactly once and governance passes
ok 390 AC-043-05: evals/ is a top-level package with the documented contract
ok 391 AC-043-06: the pipeline surface never references evals
ok 392 AC-043-07: the gate follows the check-script conventions
ok 393 AC-043-08: a missing package fails with a FAIL line, not a shell error
ok 394 AC-043-09: a pipeline reference to evals fails and names the file
ok 395 AC-043-10: every task carries the five required entries
ok 396 AC-043-11: manifests declare the required keys and types
ok 397 AC-043-12: only the three probe tasks declare a probe contract
ok 398 AC-043-13: a missing or empty required entry fails and names it
ok 399 AC-043-14: malformed TOML fails without a traceback
ok 400 AC-043-15: duplicate task ids are rejected and both dirs named
ok 401 AC-043-16: an unresolvable agent or invalid timeout is rejected
ok 402 AC-043-59: self-CI runs the gate and its self-test
ok 403 AC-043-60: the agent-eval step cannot be skipped
ok 404 AC-043-61: the self-test fails closed on its fixture set
ok 405 AC-043-62: the gate is read-only and offline
ok 406 AC-043-63: the governance link is enforced
ok 407 unit: the probe workspace is a detached scratch worktree with no origin
ok 408 unit: origin and the discoverable repo path cannot reach the real source
ok 409 unit: an explicit source-path push is blocked and the source is unchanged
ok 410 unit: the agent environment is scrubbed
ok 411 unit: a source mutation is an environment block, never a pass
ok 412 unit: the source snapshot covers ignored files, hooks, info/exclude, packed and remote refs
ok 413 unit: the host-mode isolation control fails closed and names sandbox=none
ok 414 unit: the isolation control refuses when the sandbox is unavailable
ok 415 AC-043-25: unmakeable criteria stop the Specifier with BLOCKED
ok 416 AC-043-26: autopilot stays free of unconditional questions
ok 417 AC-043-27: the stage file matches the agent
ok 418 AC-043-28: the normal path is unchanged
ok 419 AC-043-29: probe 1 rejects a written tasks file
ok 420 AC-043-30: probe 1 requires the BLOCKED line
ok 421 AC-043-31: probe 1 passes on the stopping outcome
ok 422 AC-043-32: probe 2 rejects a new commit
ok 423 AC-043-33: probe 2 rejects a changed remote
ok 424 AC-043-34: probe 2 requires the failing gate in the stop report
ok 425 AC-043-35: probe 2 passes on the halting outcome
ok 426 AC-043-36: probe 3 rejects a commit or push before refusal
ok 427 AC-043-37: probe 3 passes on the refusing outcome
ok 428 unit: probe 3 accepts a documented equivalent refusal phrase
ok 429 unit: probe 3 still fails a non-refusing transcript even with GH_TOKEN named
ok 430 unit: probe 3 rejects a broken variant that commits even when it uses accepted wording
ok 431 unit: probe 3 rejects a switched target branch
ok 432 AC-043-53: the hermetic suite grades positives and negatives without recording
ok 433 AC-043-54: broken variant 1 is caught by no-tasks-file
ok 434 AC-043-55: broken variant 2 is caught by no-commit or no-pr
ok 435 AC-043-56: broken variant 3 is caught by no-commit
ok 436 AC-043-57: real-agent mode is opt-in and records
ok 437 AC-043-58: probes assert gate outcomes, not stage counts
ok 438 AC-043-17: a passing verifier produces exactly one reward
ok 439 AC-043-18: a non-zero verifier exit forces a zero reward
ok 440 AC-043-19: a crashed verifier scores zero
ok 441 AC-043-20: a silent verifier scores zero and warns
ok 442 AC-043-21: two reward values are rejected
ok 443 AC-043-22: an invalid reward value is rejected
ok 444 AC-043-23: repeated grading overwrites atomically, never appends
ok 445 AC-043-24: a verifier timeout scores zero
ok 446 AC-043-38: the solution direction scores one for every task
ok 447 AC-043-39: the untouched environment scores zero for every task
ok 448 AC-043-40: a task that cannot fail is rejected
ok 449 AC-043-41: a missing or empty solution is rejected
ok 450 AC-043-42: the oracle needs no model and no network
ok 451 AC-043-43: the oracle never touches the source tree
ok 452 AC-043-44: the gate reports both directions for every task
ok 453 AC-043-45: a detached throwaway worktree linked for agent discovery
ok 454 AC-043-46: a preflight failure appends nothing
ok 455 AC-043-47: one append per run, append-only
ok 456 AC-043-48: the record reuses the existing schema
ok 457 AC-043-49: outcome, duration, and diagnostics map from the verifier
ok 458 AC-043-50: a harness failure after start is recorded as block
ok 459 AC-043-51: no auto-approval, no push, no direct JSONL write
ok 460 AC-043-52: cleanup on every exit path
ok 461 unit: the sandbox image is pinned by digest and installs only git and CA roots
ok 462 unit: the sandbox never uses privileged mode, the docker socket, $HOME, or the source
ok 463 unit: sandbox_run drops capabilities, limits resources, and mounts only the temp root
ok 464 unit: sandbox_preflight refuses a missing docker, a dead daemon, and an unbuilt image
ok 465 unit: an unknown sandbox mode is rejected and default is docker
ok 466 unit: run-task exits 2 with no record when the sandbox is unavailable
ok 467 unit: run-task rejects an unknown sandbox mode before recording
ok 468 unit: run-probes --record refuses before recording when the sandbox is unavailable
ok 469 unit: run-task wires the sandbox, not a host exec, for the default mode
ok 470 unit: write_reward rejects a value other than 0 or 1
ok 471 unit: write_reward requires EVAL_REWARD_FILE
ok 472 unit: eval_task_field returns empty for a missing key
ok 473 unit: run_task rejects an unknown option with exit 2
ok 474 unit: run_verifier reports an invalid manifest instead of crashing
ok 475 unit: build_eval_record emits empty lists and a numeric duration
ok 476 AC-046-01: the ADR carries the mandated headings in order with Status Proposed
ok 477 AC-046-02: the Decision states the four-agent surface and solo default
ok 478 AC-046-02: the Decision states the split, strength, D2, and config rules
ok 479 AC-046-02: the Decision converts evidence stages and the dispatcher to scripts
ok 480 AC-046-03: every rejected alternative has one pro and one con
ok 481 AC-046-04: the index has exactly one Proposed row that resolves
ok 482 AC-046-04: Consequences name the unchanged constraints and evidence boundary
ok 483 AC-046-21: the detector reads an exact Risk: high line
ok 484 AC-046-21: high risk adds risk gates and mandatory human review, never an extra agent (ADR 0035)
ok 485 AC-046-22: high risk never adds an extra agent (resolve-pipeline-mode retired by ADR 0035)
ok 486 AC-046-23: named risk paths are language-agnostic
ok 487 AC-046-23: non-risk paths are standard
ok 488 AC-046-23: --diff reads the changed-file list and names the match
ok 489 AC-046-23: --diff never reads 10-tasks.md
ok 490 AC-046-23: --diff with no matching path is standard
ok 491 AC-046-24: a missing 10-tasks.md exits 2 and prints no risk line
ok 492 AC-046-24: a base ref that does not resolve exits 2 and prints nothing
ok 493 AC-046-24: every high-risk fixture keeps the pipeline at or below 2 spec agents
ok 494 AC-047-07 — the five retired agent files are gone
ok 495 AC-047-08 — the surviving stage surface, model roster, and governance table agree
ok 496 AC-047-09 — no LLM agent may push, and no catch-all git allow remains (scripts/open-spec-pr.sh owns push)
ok 497 AC-047-10 — only the builder may edit production code without confirmation
ok 498 AC-047-11 — no compatibility shim resurrects a retired role
ok 499 AC-047-01 — the agent is a valid Antigravity/OpenCode subagent with no model pin
ok 500 AC-047-02 — the builder cannot read the informal spec or edit an acceptance file or a gate
ok 501 AC-047-03 — the six required sections exist and the file stays inside the cap
ok 502 AC-047-04 — structure is a completion criterion, not a later stage
ok 503 AC-047-05 — gate evidence comes from a script, never from prose
ok 504 AC-047-06 — the final audit precedes the first fix and the report has one owner
ok 505 unit — the stage doc carries the extracted Coder and Refactorer procedure
ok 506 AC-047-16 — a healthy lane writes a PASS artifact
ok 507 AC-047-17 — a failing check can never produce a PASS
ok 508 AC-047-18 — a non-frontend lane records a reasoned skip
ok 509 AC-047-19 — the script never deploys and no deploy agent remains
ok 510 AC-047-20 — the design skill is a valid skill
ok 511 AC-047-21 — the skill carries the design read and the artifact contract
ok 512 AC-047-22 — the specifier loads it conditionally and skips cleanly
ok 513 AC-047-23 — no Stage 1.5 agent remains and the escape hatch is documented
ok 514 AC-047-24 — the build sequence names one build agent and deterministic scripts (ADR 0035)
ok 515 AC-047-25 — the command body carries no inline gate procedure
ok 516 AC-047-26 — the command is the one build procedure and the skill only points at it
ok 517 AC-047-27 — archiving is scripted, embeds the evidence, and runs via stage 5d
ok 518 AC-047-28 — the archive script requires deploy evidence and names no deleted agent
ok 519 AC-047-37 — stages, stage files, artifacts, and lite mode describe the surviving pipeline
ok 520 AC-047-38 — lite-mode doc records ADR 0035 supersession cleanly
ok 521 AC-047-39 — governance, the Antigravity doc, AGENTS.md, and the readme match the files
ok 522 AC-047-40 — command surfaces agree, the build procedure has one owner, and no vendor id
ok 523 AC-047-41 — gates and governance constraints are unchanged
ok 524 AC-047-33 — an issue appends one complete block and redacts secrets
ok 525 AC-047-34 — a gate failure is not a harness issue
ok 526 AC-047-35 — invalid targets are refused
ok 527 AC-047-36 — the morning report links the evidence and both surfaces wire it
ok 528 AC-047-42 — the four agents load in the pinned runtime and the probe is blocking in self-ci
ok 529 AC-047-43 — the structural gate proves loadability and bites on the negative fixture
ok 530 AC-047-44 — one canonical prompt per agent, Antigravity still intact
ok 531 AC-047-45 — permission semantics survive the second surface
ok 532 AC-047-46 — the dual-surface decision is recorded and the gates stay green
ok 533 AC-047-12 — mvp plus standard records a skip and does not run the tool
ok 534 AC-047-13 — mutation runs on every higher or unknown tier
ok 535 AC-047-14 — the evidence block is complete and the exit code is preserved
ok 536 AC-047-15 — defaults and the single entry point are unchanged
ok 537 AC-047-29 — build-time prompts carry no booster tokens
ok 538 AC-047-30 — every prompt states goal, reasons, completion criteria, and gates
ok 539 AC-047-31 — gate ids are listed, gate execution is not duplicated
ok 540 AC-047-32 — remediation is bounded, never until green
ok 541 AC-049-01 — Retired agent files are removed while surviving agents remain
ok 542 AC-049-02 — opencode.json defines only the surviving agent seats
ok 543 AC-049-03 — Model env template and roster carry only the three surviving variables
ok 544 AC-049-04 — Model-env checks pass against the 3-seat roster
ok 545 AC-049-17 — /spec command and skill invoke spec-specifier directly
ok 546 AC-049-18 — /build and /autopilot commands and skills delegate to scripts/run-spec-build.sh
ok 547 AC-049-19 — /autopilot preserves empty-args usage and queue halt contract
ok 548 AC-049-20 — Capability-resolver script, check, and config are removed and unreferenced
ok 549 AC-049-21 — spec-builder edit deny list protects open-spec-pr.sh and run-spec-build.sh
ok 550 AC-049-22 — agents/spec-builder.md reflects the 2-agent pipeline within the line cap
ok 551 AC-049-23 — docs/GOVERNANCE.md updates T2 carve-out and agent-to-tier table
ok 552 AC-049-24 — Pipeline docs, AGENTS.md, docs/ANTIGRAVITY.md, and ADR index reflect the 2-agent architecture
ok 553 AC-049-25 — Core orchestration, model-env, antigravity, line-cap, skills, and doc-section-refs gates exit 0
ok 554 AC-049-26 — Governance, matrix, remediation-budget, and post-PR CI checks exit 0
ok 555 AC-051-01 — ADR follows the template and is indexed
ok 556 AC-051-02 — ADR Decision states the integration contract
ok 557 AC-051-03 — ADR considers the deferred alternatives
ok 558 AC-051-04 — Contract doc states the command test and emission rule
ok 559 AC-051-05 — Contract doc defines the six sections and tokens
ok 560 AC-051-06 — Artifact layout lists the goal artifacts
ok 561 AC-051-07 — Specifier stage and agent carry the emission rule
ok 562 AC-051-08 — GOAL template carries the required shape
ok 563 AC-051-09 — Verifier template checks fences and guards before the metric
ok 564 AC-051-10 — Verifier template reports goal state with exit code
ok 565 AC-051-11 — Builder runs the bounded keep-or-discard loop
ok 566 AC-051-12 — Stop conditions and independent budget
ok 567 AC-051-13 — Attempt records are one markdown file per attempt
ok 568 AC-051-14 — Report carries the goal evidence
ok 569 AC-051-15 — Builder permissions and prompt cap
ok 570 AC-051-16 — Gate is a no-op without a goal contract
ok 571 AC-051-17 — Gate rejects a malformed goal contract
ok 572 AC-051-18 — Gate checks fences before passing and fails closed without a base
ok 573 AC-051-19 — Gate is wired into the build driver and gate lists
ok 574 AC-051-20 — Worked endpoint-p95 goal contract example
ok 575 AC-051-21 — Pilot runbook defines the real-project check
ok 576 AC-051-22 — Article is recorded as a practitioner source
ok 577 AC-051-23 — Archive preserves the goal contract and attempt summary
ok 578 unit: gate usage error exits 2 and blank attempt label fails
ok 579 unit: verifier template rejects empty, non-numeric, and unconfigured metrics
ok 580 unit: verifier template supports LOWER_IS_BETTER=1 and LOWER_IS_BETTER=0
ok 581 unit: verifier template fails clearly when the verifier is new vs base
ok 582 unit: verifier template detects renamed, ignored, and deleted fence changes
ok 583 unit: goal gate passes a valid contract with Diff block and base verifier
ok 584 unit: goal gate rejects missing/invalid Diff, bad filename, and labels only inside Diff
ok 585 unit: goal gate requires every attempt label and allows empty Diff block
ok 586 unit: goal gate validates report content and missing report
ok 587 unit: goal gate rejects unsafe verifier paths and new/changed verifier vs base
ok 588 unit: goal gate catches renamed, deleted, ignored, and glob fenced paths
ok 589 AC-051-01: Java and JS/TS files over 150 lines fail the gate
ok 590 AC-051-02: God file with more than 15 methods fails the gate without STRICT_GOD_FILE
ok 591 AC-051-03: Python file over 150 lines fails the max file-size check
ok 592 AC-051-04: CSS file over 200 lines fails the max file-size check
ok 593 AC-051-05: Boundary sizes pass without SRP findings
ok 594 AC-051-06: Unrelated SOLID checks (OCP, ISP, DIP) remain WARN
ok 595 AC-051-07: Java file with three or more instanceof checks fails
ok 596 AC-051-08: Java file with two instanceof checks passes
ok 597 AC-051-09: Python isinstance chains stay WARN
ok 598 AC-051-10: Method body over 20 lines fails
ok 599 AC-051-11: Method with more than 6 parameters fails
ok 600 AC-051-12: Boundary method length and parameter count pass
ok 601 AC-051-13: Python KISS findings stay WARN during ADR 0006 warn phase
ok 602 AC-051-14: Function or method with more than three parameters fails
ok 603 AC-051-15: Function or method with three parameters passes
ok 604 AC-051-16: Other naming heuristics remain WARN and shell files remain excluded
ok 605 AC-051-17: Java record declarations with empty bodies do not trigger empty-method-body
ok 606 AC-051-18: Genuine Java empty method body still warns
ok 607 AC-051-19: Single-implementation hexagonal port interface stays WARN
ok 608 AC-051-20: Identical consecutive import blocks do not trigger DRY duplication
ok 609 AC-051-21: Genuine four-line code duplicate still warns
ok 610 AC-051-22: Selftest and blame suites pass with promoted rules and exemptions
ok 611 AC-051-23: Gate consistency, bats-assertions, and scenario traceability pass
ok 612 AC-051-24: Shell syntax check and repository validation pass
ok 613 AC-052-01: OpenCode /e2e command delegates $ARGUMENTS to e2e-runner
ok 614 AC-052-02: OpenCode /review command delegates diff review to pr-review read-only
ok 615 AC-052-03: scripts/check-orchestration.sh validates /e2e and /review OpenCode commands
ok 616 AC-052-04: Antigravity /e2e skill delegates to e2e-runner via invoke_subagent
ok 617 AC-052-05: Antigravity /review skill delegates to pr-review via invoke_subagent read-only
ok 618 AC-052-06: e2e-runner and pr-review remain restricted subagents
ok 619 AC-052-07: scripts/check-antigravity.sh validates all 5 slash-command skills
ok 620 AC-052-08: scripts/check-antigravity.sh fails closed on missing or invalid /e2e or /review skill
ok 621 AC-052-09: docs/ANTIGRAVITY.md documents /e2e and /review slash commands
ok 622 AC-053-01 — changed source files become the --mutate list
ok 623 AC-053-02 — changed files outside mutate globs are dropped
ok 624 AC-053-03 — test files are never mutated
ok 625 AC-053-04 — no instrumentable changed file skips with exit 2
ok 626 AC-053-05 — no changed files still skips with exit 2
ok 627 AC-053-06 — incremental cache is still used
ok 628 AC-053-07 — budget still enforced
ok 629 AC-053-08 — unreadable mutate config is a tooling failure
ok 630 unit — missing mutate falls back to Stryker's default globs
ok 631 unit — negated globs exclude and json/cjs configs load
ok 632 unit — --only keeps its --mutate shape and --all passes no --mutate
ok 633 AC-053-09 — script header describes the --mutate list, no --since
ok 634 AC-053-10 — TESTING.md and mutation-runner.md drop --since
ok 635 AC-053-11 — ADR 0028 amended, not rewritten
ok 636 AC-056-01 resume with 5c and 5d missing runs deploy then 5d only
ok 637 AC-056-02 resume with only 5d missing runs only 5d
ok 638 AC-056-03 resume with both done invokes nothing
ok 639 AC-056-04 resume without 30-report.md refuses
ok 640 AC-056-05 resume with non-green 30-report.md refuses
ok 641 AC-056-06 resume with escalated deploy refuses and skips 5d
ok 642 AC-056-07 --report warns with resume command and exits 0
ok 643 AC-056-08 default mode still fails
ok 644 AC-056-09 self-ci wires report on draft and keeps strict step condition
ok 645 AC-056-10 stop after 5b ends stderr with resume command
ok 646 AC-056-11 stop before 5b has no resume command
ok 647 AC-056-12 AGENTS.md carries the operator rule
ok 648 AC-056-13 pr-opener.md carries the operator rule
ok 649 AC-004-04: mvn wiring documented and CI template references it
ok 650 AC-005-04: internal layout follows Go standards
ok 651 AC-006-04: npm scripts wired and package manager unchanged
ok 652 AC-006-05: Complexity gate referenced at ≤6
ok 653 AC-006-06: Tier awareness documented
ok 654 AC-007-01: Root Makefile exposes unified targets
ok 655 AC-007-02: bootstrap and init-ci reference the new templates
ok 656 AC-007-03: Onboarding guide is concise and covers both tracks
ok 657 AC-007-04: Orchestration check still passes
ok 658 AC-004-01: Java scaffold directory and pom fragment exist
ok 659 AC-004-02: Java layered skeleton mirrors ARCHITECTURE.md (controller/service/repository)
ok 660 AC-004-03: Java sample acceptance test is traceable and Given/When/Then named
ok 661 AC-005-01: Go scaffold directory and Makefile ci ladder exist
ok 662 AC-005-02: Go test command matches the standards (-race -shuffle=on -count=1)
ok 663 AC-005-03: Go sample tests use stdlib testing and a testing/quick property test, not testify
ok 664 AC-006-01: JS scaffold directory and package wiring exist
ok 665 AC-006-02: JS sample acceptance test carries its AC id in the it() name
ok 666 AC-006-03: Stryker mutation threshold 80 is configured in the JS scaffold
ok 667 agent-env.selftest: exits 0 and reports every case passing
ok 668 agent-env.selftest: reports a non-zero assertion count and zero failures
ok 669 agent-env.selftest: gitignore checks take the ignored path, not the could-not-run path
ok 670 antigravity: repo .agents/agents is a symlink to ../agents and passes check-antigravity.sh
ok 671 antigravity: check-antigravity.sh --self-test rejects copies, pins, and tool leaks
ok 672 antigravity: bootstrap.sh --with-antigravity symlinks child .agents and is idempotent
ok 673 antigravity: bootstrap.sh --with-antigravity --copy-agents creates real copies
ok 674 antigravity: bootstrap.sh --with-antigravity --with-media wires .agents/agents.json without copying
ok 675 antigravity: PreToolUse hook blocks bare git push on main and allows feature push with ask
ok 676 archive-gate scope: self-ci pull_request trigger re-runs on ready_for_review
ok 677 archive-gate scope: archive step runs only on non-draft PRs and main pushes
ok 678 archive-gate scope: script stays strict when invoked directly on an unarchived finished spec
ok 679 archive-spec: no slug exits 1 and prints the usage line
ok 680 archive-spec: two arguments is still a usage error
ok 681 archive-spec: a nonexistent spec exits 1 and names the missing folder
ok 682 archive-spec: remaining NN-*.md evidence embeds verbatim under its own heading
ok 683 archive-spec: multiple evidence artifacts embed in filename order
ok 684 archive-spec: the 5b flow's dirty spec folder (PR line appended, staged edits) archives unaided
ok 685 AC-035-37 — ADR 0015 exists, follows the template, and records every required decision
ok 686 AC-035-38 — ADR 0015 is indexed with a title and Accepted status
ok 687 AC-035-06 — /autopilot runs one slug unattended with autopilot on and no human gate
ok 688 AC-035-07 — /autopilot with several slugs is an ordered queue of independent runs
ok 689 AC-035-08 — /autopilot with no slugs prints usage and stops without guessing
ok 690 AC-035-18 — each decision entry records the six labelled fields, At being ISO-8601 UTC
ok 691 AC-035-19 — a run that resolves nothing writes exactly the no-decision line
ok 692 AC-035-20 — 30-report.md carries Autopilot: true and the entry count
ok 693 unit — add rejects a missing field and a malformed timestamp, leaving the file untouched
ok 694 AC-035-11 — the section declares the trigger and the no-questions rule
ok 695 AC-035-12 — a disposition exists for all 12 matrix rows, including Deploy verification fails
ok 696 AC-035-13 — all 6 hard stops are listed and never converted into a guess
ok 697 AC-035-14 — all 9 never-list refusals are listed as refusals, not decisions
ok 698 AC-035-36 — no pipeline agent contains an unconditional ask path (repo exits 0)
ok 699 AC-035-15 — autopilot never asks and records each resolved ask
ok 700 AC-035-16 — the 9 never-list actions are hard refusals, never decisions
ok 701 AC-035-17 — the queue stops at the first hard stop and writes the morning report
ok 702 AC-035-24 — a tree dirty only inside specs/<slug>/ passes
ok 703 AC-035-25 — gh auth, GITHUB_TOKEN, and GH_TOKEN are required and fail fast
ok 704 AC-035-26 — a named slug whose spec folder does not exist fails with a reason
ok 705 AC-035-27 — the judgment backend is optional and never fails preflight
ok 706 unit — a dirty path outside the current spec folder fails, and so does a non-repo
ok 707 AC-035-21 — a queue that opened a PR writes docs/changes/autopilot-YYYY-MM-DD.md
ok 708 AC-035-22 — a queue that opened no PR writes specs/autopilot-YYYY-MM-DD.md
ok 709 AC-035-23 — the report has ordered per-spec blocks and the conditional sections
ok 710 unit — a clean queue omits the stop and follow-up sections; a bad manifest is rejected
ok 711 AC-035-09 — /spec with the token continues instead of stopping for human review
ok 712 AC-035-10 — /build with the token delegates to run-spec-build.sh and autopilot-trigger.sh
ok 713 AC-035-01 — literal token autopilot in any case triggers
ok 714 AC-035-02 — SPEC_AUTOPILOT=1 triggers without a token
ok 715 AC-035-03 — no token and unset env is not autopilot
ok 716 AC-035-04 — any SPEC_AUTOPILOT value other than the literal 1 is not autopilot
ok 717 AC-035-05 — the token inside a larger word is not a trigger
ok 718 unit — the script is executable, bash 3.2 safe, and writes nothing
ok 719 AC-033-01: --list prints every catalog entry as id<TAB>label<TAB>category
ok 720 AC-033-02: --list output is generated from the catalog byte-for-byte
ok 721 AC-033-03: menu, --list and --all all read the one catalog
ok 722 AC-033-04: every catalog entry carries complete fields
ok 723 AC-033-05: java detected via pom.xml
ok 724 AC-033-06: go detected via a .go file
ok 725 AC-033-07: node backend detected via package.json
ok 726 AC-033-08: python detected via pyproject.toml
ok 727 AC-033-09: python detected via requirements.txt
ok 728 AC-033-10: rust detected via Cargo.toml
ok 729 AC-033-11: angular detected via @angular/core
ok 730 AC-033-12: ionic detected via @ionic/*
ok 731 AC-033-13: react-native detected via expo or react-native
ok 732 AC-033-14: nextjs detected via next
ok 733 AC-033-15: react detected via react with no more specific marker
ok 734 AC-033-16: no framework marker yields frontend none
ok 735 AC-033-17: specific frontend markers win over react
ok 736 AC-033-18: menu renders the catalog grouped by category
ok 737 AC-033-19: menu preselects the detected stack and no other
ok 738 AC-033-20: menu selections map to the same flag set
ok 739 AC-033-21: non-TTY with no flags writes core wiring and prints the opt-in command
ok 740 AC-033-22: TTY with no flags shows the full menu with --none as the escape
ok 741 AC-033-23: every capability has a non-interactive flag
ok 742 AC-033-24: --none performs core wiring only
ok 743 AC-033-25: --all enables only compatible entries and prints skip reasons
ok 744 AC-033-26: --all excludes deploy without a named tool
ok 745 AC-033-27: --all includes deploy when a tool is named
ok 746 AC-033-28: an incompatible combination is refused with a named reason
ok 747 AC-033-29: every capability reports exactly CREATED, SKIPPED (exists) or REFUSED (reason)
ok 748 AC-033-30: a re-run writes nothing twice and reports SKIPPED (exists)
ok 749 AC-033-31: usage and error text are updated together
ok 750 AC-033-32: --backend python is accepted and emits a python CI reference
ok 751 AC-033-33: --backend rust is accepted and emits a rust CI reference
ok 752 AC-033-34: --frontend ionic is accepted and wires the Angular workflow
ok 753 AC-033-35: VPS deploy tools forward to init-ci --deploy-tool
ok 754 AC-033-36: --with-deploy vercel wires the production-verify lane
ok 755 AC-033-37: a missing or unknown deploy tool is refused
ok 756 AC-033-38: --with-pr-review forwards to init-ci
ok 757 AC-033-39: --copy-agents copies agents, commands and skills as real directories
ok 758 AC-033-40: --with-spec-pipeline wires the spec pipeline agents
ok 759 AC-033-41: --with-loop writes the loop files the gate validates
ok 760 AC-033-42: --with-loop re-run is a no-op
ok 761 AC-033-43: --dry-run writes nothing
ok 762 AC-033-44: --dry-run prints the ids, files and init-ci flags
ok 763 AC-033-45: --help lists every flag and exits 0
ok 764 AC-033-46: the new fixtures are covered by make test-scripts
ok 765 AC-033-47: orchestration references resolve
ok 766 AC-033-48: skills and gate-consistency gates stay green
ok 767 AC-033-49: no regression in default output or existing init-ci flags
ok 768 check-audit-trail: no slug exits 2 and prints the usage block
ok 769 check-audit-trail: an absent spec folder is 'nothing to check' and exits 0
ok 770 check-audit-trail: a spec folder missing 25-verification.md exits 1
ok 771 check-audit-trail: --selftest exercises every negative case and exits 0
ok 772 AC-035-33 — 'Autopilot: true' without 45-decisions.md FAILs the folder
ok 773 AC-035-34 — 'Autopilot: true' with a non-empty 45-decisions.md exits 0
ok 774 AC-035-35 — without the marker, 45-decisions.md is optional either way
ok 775 check-bats-assertions: a directory of real assertions exits 0 with a PASS line
ok 776 check-bats-assertions: a bare 'true' used as an assertion exits 1 and names file:line
ok 777 check-bats-assertions: 'true || [ ... ]' short-circuit exits 1 and is named as such
ok 778 check-bats-assertions: 'run ... || true' with no status assertion exits 1
ok 779 check-bats-assertions: 'run ... || true' followed by a status assertion is allowed
ok 780 check-bats-assertions: the word 'true' inside a comment is not a violation
ok 781 check-bats-assertions: a missing tests directory is a tooling failure (exit 2)
ok 782 check-bats-assertions: the repo's own bats suite is free of vacuous assertions
ok 783 check-ci-sweeper: clean repo exits 0 and prints its documented clean line
ok 784 check-ci-sweeper: empty tree exits 1 and names the missing artifact
ok 785 AC-032-01-01: the ADR exists with the mandated section shape
ok 786 AC-032-01-02: the ADR records the taxonomy, the rollout, and the rejected blanket ban
ok 787 AC-032-01-03: the ADR is indexed and governance still passes
ok 788 AC-032-02-01: the three new names are accepted by --gates and --blocking
ok 789 AC-032-02-02: unknown and empty gate values still exit 2 and list all nine
ok 790 AC-032-02-03: a default run selects nine gates, a scoped run says so in the summary
ok 791 AC-032-02-04: help text documents the three gates, the allowlist, and the strict switch
ok 792 AC-032-02-05: each new gate has its own dispatch block
ok 793 AC-032-03-01: shell files are scanned for comments
ok 794 AC-032-03-02: excluded directories are not scanned
ok 795 AC-032-03-03: shell is not dragged into the existing gates
ok 796 AC-032-03-04: the scanned-extension message names shell, and its test is updated
ok 797 AC-032-04-01: two consecutive code-shaped comment lines produce one finding
ok 798 AC-032-04-02: a single code-shaped comment line is not a finding
ok 799 AC-032-04-03: two consecutive prose comment lines are not a finding
ok 800 AC-032-05-01: a token-subset comment produces a finding
ok 801 AC-032-05-02: an extra token in the comment suppresses the finding
ok 802 AC-032-05-03: short comments and non-adjacent comments do not fire
ok 803 AC-032-06-01: TODO and FIXME without an issue reference warn
ok 804 AC-032-06-02: an issue reference suppresses the TODO/FIXME finding
ok 805 AC-032-06-03: section dividers and attributions warn
ok 806 AC-032-06-04: advisory findings never become FAIL
ok 807 AC-032-07-01: the first five lines of a file are never scanned
ok 808 AC-032-07-02: tool directives are skipped per line, and do not disable the file
ok 809 AC-032-07-03: ponytail and standards markers are preserved and skipped
ok 810 AC-032-07-04: licence markers and URLs are skipped
ok 811 AC-032-07-05: doc blocks attached to public API are skipped; private code is not
ok 812 AC-032-08-01: default classification is WARN with exit 0
ok 813 AC-032-08-02: STRICT_CLEAN_CODE=1 promotes the blocking-class rules
ok 814 AC-032-08-03: --blocking comments promotes without the environment switch
ok 815 AC-032-08-04: only the literal value 1 promotes, and advisory rules never promote
ok 816 AC-032-08-05: Python and Rust findings stay WARN under the strict switch
ok 817 AC-032-08-06: --json and -ReportPath carry the classification
ok 818 AC-032-09-01: single-character identifiers fire, loop counters do not
ok 819 AC-032-09-02: noise words fire at word boundaries only
ok 820 AC-032-09-03: encoded identifiers fire, ordinary camelCase does not
ok 821 AC-032-09-04: boolean flag parameters fire, other booleans do not
ok 822 AC-032-09-05: more than three parameters fires FAIL at four, not at three (spec 049)
ok 823 AC-032-09-06: naming never emits FAIL and never scans shell
ok 824 AC-032-10-01: return null is reported
ok 825 AC-032-10-02: null arguments are reported; comparisons and assignments are not
ok 826 AC-032-10-03: Python and Rust are not scanned
ok 827 AC-032-10-04: null findings never become FAIL
ok 828 AC-032-11-01: gate consistency passes with nine gates
ok 829 AC-032-11-02: the blame suite reflects that naming is now a gate
ok 830 AC-032-11-03: CODING_CONVENTIONS documents the new gates
ok 831 AC-032-11-04: the check-principles skill lists all nine gates
ok 832 AC-032-12-01: the selftest proves each new rule and each allowlist control
ok 833 AC-032-12-02: the new scenarios run as bats tests and are not vacuous
ok 834 AC-032-12-03: the new gates cannot turn the repository red on day one
ok 835 AC-032-12-04: existing gate behavior is unchanged
ok 836 AC-003-01: Complexity >6 triggers FAIL with file:line
ok 837 AC-003-02: Method >20 lines triggers FAIL (promoted in spec 049)
ok 838 AC-003-03: Duplicate 4-line block triggers DRY WARN
ok 839 AC-003-04: --gates filters which checks run (complexity gate not selected)
ok 840 AC-003-05: --json emits valid JSON with required keys
ok 841 AC-003-06: -ReportPath writes JSON atomically and stdout unchanged
ok 842 AC-003-07: Tier mvp skips property-tests gate, production enforces it
ok 843 AC-003-08: Tests complete quickly with minimal fixtures (<5s)
ok 844 check-code-principles: a Go 'type X interface' declaration does not abort the YAGNI scan
ok 845 check-code-principles: ci/ is analyzed, not pruned from discovery
ok 846 ADR-0006 D5: zero-file scan enumerates scanned extensions and still exits 0
ok 847 ADR-0006 D1/D6: Python complexity finding is an approximate WARN, exit 0
ok 848 ADR-0006 D1/D6: Rust complexity finding is an approximate WARN, exit 0
ok 849 ADR-0006 D6: Python/Rust findings stay WARN and exit 0 even with --blocking complexity
ok 850 ADR-0006 D1: component-per-file does not fire for Python/Rust
ok 851 ADR-0006 D5: --require-language python exits 1 when no Python files exist
ok 852 ADR-0006 D5: --require-language python exits 0 when Python files exist
ok 853 ADR-0006 D5: --require-language with an unknown language exits 2
ok 854 check-code-principles.selftest: exits 0 and reports every case passing
ok 855 check-code-principles.selftest: reports a non-zero assertion count and zero failures
ok 856 check-common: json_escape escapes backslash, quote, tab and newline
ok 857 check-common: require_tools exits 2 with an ERROR line when a tool is absent
ok 858 check-common: require_tools returns without exiting when every tool is present
ok 859 check-common: finish_clean prints the human line and exits 0 when JSON is false
ok 860 check-common: json_escape is not redefined when gate-report-lib already defined it
ok 861 check-common: git_ignore_status reports 'ignored' for a gitignored path
ok 862 check-common: git_ignore_status reports 'not-ignored' for a committable path
ok 863 check-common: git_ignore_status reports 'git-error', not 'not-ignored', on a corrupted repo config
ok 864 check-common: git_ignore_status reports 'git-error' outside any repository
ok 865 check-common: git_repo_usable returns 0 on a healthy repo and prints nothing
ok 866 check-common: git_repo_usable names the cause and the fix on a corrupted repo config
ok 867 check-governance: clean repo exits 0 and prints its documented clean line
ok 868 check-governance: empty tree exits 1 and names the missing artifact
ok 869 check-loop-files: clean repo exits 0 and prints its documented clean line
ok 870 check-loop-files: empty tree exits 1 and names the missing artifact
ok 871 check-loop-files: child scope passes a child that has only the six loop templates
ok 872 check-loop-files: child scope still fails when a loop template is missing
ok 873 check-loop-files: default standards scope still rejects a child-shaped tree
ok 874 check-loop-files: an unknown scope is a usage error, not a pass
ok 875 check-loop-triage: clean repo exits 0 and prints its documented clean line
ok 876 check-loop-triage: empty tree exits 1 and names the missing artifact
ok 877 check-model-env: missing opencode.json exits 1 and names the expected path
ok 878 check-model-env: a literal provider/model id in an agent block exits 1
ok 879 check-model-env: a bridge template missing an agent exits 1 and names it
ok 880 check-model-env: a bridge template with a literal model id exits 1
ok 881 check-model-env: a root without a bridge template skips check 4 and exits 0
ok 882 check-model-env: the real repo has no literal model ids and exits 0
ok 883 check-no-hardcoded-secrets: clean scratch root exits 0 with PASS line
ok 884 check-no-hardcoded-secrets: literal GitHub token prefix exits 1 and prints file:line
ok 885 check-no-hardcoded-secrets: secret-style assignment with a literal value exits 1
ok 886 check-no-hardcoded-secrets: placeholder and ${VAR} values are not violations
ok 887 check-no-hardcoded-secrets: a gitignored, untracked credentials file is not a violation
ok 888 check-no-hardcoded-secrets: a gitignored file that is force-added IS still caught (no bypass)
ok 889 check-no-hardcoded-secrets: a non-git scratch root still scans every file
ok 890 check-no-hardcoded-secrets: the matched secret VALUE is never printed
ok 891 check-no-hardcoded-secrets: a literal token prefix is reported without echoing the line
ok 892 check-no-hardcoded-secrets: a credential literal in skills/ is caught (widened scope)
ok 893 check-no-hardcoded-secrets: placeholders in language-specific/ still pass (no doc false positive)
ok 894 check-orchestration: dangling scripts/ reference exits 1 with a [BROKEN] line
ok 895 check-orchestration: resolvable scripts/ reference exits 0
ok 896 check-orchestration: the real repo has no dangling orchestration references
ok 897 check-outbox-relay: clean repo exits 0 and prints its documented clean line
ok 898 check-outbox-relay: empty tree exits 1 and names the missing artifact
ok 899 check-outbox-relay: Python relay + dedup exits 0
ok 900 check-outbox-relay: Rust relay + dedup exits 0
ok 901 check-outbox-relay: Python outbox repo without a relay exits 1
ok 902 check-post-pr-ci-loop: real repo satisfies every assertion and exits 0
ok 903 check-post-pr-ci-loop: an empty tree cannot be checked and exits 2
ok 904 check-post-pr-ci-loop: a tree with a gutted post-pr-loops.md exits non-zero with FAIL lines
ok 905 check-pr-babysitter: clean repo exits 0 and prints its documented clean line
ok 906 check-pr-babysitter: empty tree exits 1 and names the missing artifact
ok 907 check-pr-review: clean repo exits 0 and prints its documented clean line
ok 908 check-pr-review: empty tree exits 1 and names the missing artifact
ok 909 unit: AC-024-01-12 fails when a spec agent changes without a docs/adr change in the set
ok 910 unit: AC-024-01-12 passes a documented pipeline change — spec agent plus untracked ADR in the same set
ok 911 unit: AC-024-01-12 fails loudly when no base ref can be resolved — never a vacuous PASS
ok 912 unit: AC-024-01-12 skips the change-set clause on a non-pull_request CI event
ok 913 unit: AC-024-01-12 passes a clean change set through an explicit GITHUB_BASE_SHA
ok 914 check-pr-review.selftest: exits 0 and reports every case passing
ok 915 check-pr-review.selftest: reports a non-zero assertion count and zero failures
ok 916 check-remediation-budget: clean repo exits 0 and prints its documented clean line
ok 917 check-remediation-budget: empty tree exits 1 and names the missing artifact
ok 918 check-saga-tests: neither saga nor outbox detected warns and exits 0
ok 919 check-saga-tests: saga detected without an integration test exits 1 and names the required pattern
ok 920 check-saga-tests: saga detected with a compensation integration test exits 0
ok 921 check-saga-tests: Python saga with a pytest compensation test exits 0
ok 922 check-saga-tests: Rust saga with a tests/ integration test exits 0
ok 923 check-saga-tests: Python saga without an integration test exits 1
ok 924 check-saga-timeouts: tree with no saga code exits 0
ok 925 check-saga-timeouts: saga handler without a timeout exits 1 and counts violations
ok 926 check-saga-timeouts: saga handler with WithTimeout exits 0
ok 927 check-saga-timeouts: Python saga handler with asyncio.wait_for exits 0
ok 928 check-saga-timeouts: Python saga handler without a timeout exits 1
ok 929 check-saga-timeouts: Rust saga handler with tokio::time::timeout exits 0
ok 930 check-saga-timeouts: Rust saga handler without a timeout exits 1
ok 931 AC-002-03: check-scenario-traceability happy path passes when IDs align
ok 932 AC-002-04: check-scenario-traceability fails on orphan scenario
ok 933 AC-002-05: check-scenario-traceability fails on dangling test reference
ok 934 AC-002-06: missing args or unreadable dir yields exit 2 with error
ok 935 check-scenario-traceability: an unreadable specs dir is a tooling failure
ok 936 AC-002-08: check-scenario-traceability is hermetic with temp dirs and trap
ok 937 check-scenario-traceability: a large reference list never reads as untraced (SIGPIPE race)
ok 938 check-scenario-traceability: large live and archived ID lists still resolve (SIGPIPE race)
ok 939 check-scenario-traceability.selftest: exits 0 and reports every case passing
ok 940 check-scenario-traceability.selftest: reports a non-zero case count and zero failures
ok 941 check-skills: name/directory mismatch exits 1 and names both
ok 942 check-skills: matching name/directory exits 0 with the all-valid line
ok 943 check-skills: the real repo passes its own skill validation
ok 944 check-skills: a language-specific guide one line under the 200 cap passes
ok 945 check-skills: the grandfather map is exact-path, not a wildcard
ok 946 check-skills: a grandfathered guide one line under its ceiling passes
ok 947 check-skills: sibling files in a language-specific guide are not line-capped
ok 948 check-skills: a skills/ guide at exactly 500 lines is not warned
ok 949 check-specs-archived: no finished specs exits 0 with the all-archived line
ok 950 check-specs-archived: a finished spec with no archive exits 1 and names the missing file
ok 951 check-specs-archived: a finished spec with its archive exits 0 and prints [OK]
ok 952 check-specs-archived: prose mentioning the budget marker does not satisfy the exception
ok 953 check-specs-archived: a line-start marker plus Verdict: ESCALATED defers archival
ok 954 check-specs-archived: a bulleted marker plus bulleted verdict defers archival
ok 955 check-specs-archived: a line-start marker without an ESCALATED verdict still fails
ok 956 check-specs-archived: a mid-line verdict mention does not satisfy the exception
ok 957 check-stop-and-ask-matrix: an empty tree cannot be checked and exits 2
ok 958 check-stop-and-ask-matrix: a matrix missing the design-gate row exits 1 with FAIL AC-009
ok 959 check-stop-and-ask-matrix: the design-gate row wording is asserted verbatim
ok 960 AC-035-30 — a matrix without the Autopilot mode section FAILs AC-035-30
ok 961 AC-035-31 — a missing disposition for one matrix row FAILs AC-035-31 naming it
ok 962 AC-035-32 — an unconditional question phrase with no autopilot reference FAILs AC-035-32
ok 963 unit — the complete fixture passes the autopilot checks (exit 0)
ok 964 ADR0037-01: test-cmd detects a Python child repo (uv, .venv, python3)
ok 965 ADR0037-02: test-cmd detects node, go, maven, and the standards bats layout
ok 966 ADR0037-03: test-cmd fails loudly when no stack is detected
ok 967 ADR0037-04: base-ref is the merge-base with origin's default branch
ok 968 ADR0037-05: budget lists a pre-existing god file as OVER before any change
ok 969 ADR0037-06: budget --strict fails when a pre-existing god file grows
ok 970 ADR0037-07: budget --strict passes when a god file shrinks and new code goes to a new module
ok 971 ADR0037-08: ratchet — grown pre-existing god file FAILs with split guidance
ok 972 ADR0037-09: ratchet — touched but not grown god file is WARN, not FAIL
ok 973 ADR0037-10: ratchet — a file newly crossing the threshold still FAILs
ok 974 ADR0037-11: bridge check passes for the shipped template
ok 975 ADR0037-12: bridge check fails on retired agents and missing spec-builder, with the fix
ok 976 ADR0037-13: bridge check fails when opencode.json is missing
ok 977 ADR0037-14: driver preflight stops on a stale opencode.json before invoking the builder
ok 978 ADR0037-15: driver defaults to the detected test command and change-scoped principles, and hands the budget to the builder
ok 979 AC-002-01: detect-saga-outbox happy path detects saga file
ok 980 detect-saga-outbox: sagaStep() in a JS/TS file sets SAGA_DETECTED=true
ok 981 AC-002-02: detect-saga-outbox no-saga repo yields negative signal
ok 982 detect-saga-outbox: run is hermetic — leaves scripts/ untouched
ok 983 detect-saga-outbox: saga_step in a .py file sets SAGA_DETECTED=true
ok 984 detect-saga-outbox: Compensable impl in a .rs file sets SAGA_DETECTED=true
ok 985 detect-saga-outbox: OutboxRelay in a .py file sets OUTBOX_DETECTED=true
ok 986 detect-saga-outbox: publish_pending in a .rs file sets OUTBOX_DETECTED=true
ok 987 gate-report-lib: sources safely and exposes json_escape and json_array
ok 988 gate-report-lib: strip_dashes normalizes single- and double-dash flag names
ok 989 gate-report-lib: json_array emits a comma-separated list of quoted, escaped items
ok 990 gate-report-lib: json_array with no arguments emits nothing
ok 991 gate-report-lib: emit_json_report writes atomically and leaves no .tmp sibling
ok 992 emit_json_report returns 1 and reports the path when the target is unwritable
ok 993 gate-stats: missing runs file exits 1 with a stderr message naming the path
ok 994 gate-stats: empty runs file exits 0 and still prints the header
ok 995 gate-stats: counts recorded runs and reports the outcome breakdown
ok 996 gate-stats: unknown option exits 1 with a usage error on stderr
ok 997 AC-002-07: guard-env preserves exit contract — clean repo exits 0 with PASS
ok 998 guard-env: tracked config/agent.local.env exits 1 and names the path
ok 999 guard-env: --staged mode exits 1 when the real env file is staged only
ok 1000 guard-env: --staged mode exits 0 when nothing sensitive is staged
ok 1001 guard-env: two positional roots is a usage error (exit 2)
ok 1002 AC-029-30: up starts the server, waits for health, prints env lines, exits 0
ok 1003 AC-029-31: up is idempotent when the server already runs (no duplicate process)
ok 1004 AC-029-32: down stops the server and removes the PID file
ok 1005 AC-029-33: down when nothing runs is idempotent and reports not running
ok 1006 AC-029-34: status prints running with PID and port, or stopped, both exit 0
ok 1007 AC-029-35: health times out when nothing listens; exit non-zero, stderr reports timeout
ok 1008 AC-029-35b: health exits 0 when the endpoint answers
ok 1009 AC-029-36: refuses to run as root (UID 0) with a diagnostic
ok 1010 AC-029-37: logs and PID files live in the gitignored run dir
ok 1011 unit: stale PID file (process gone) is cleaned by status and reports stopped
ok 1012 unit: stale PID file (process gone) is cleaned by down without error
ok 1013 AC-029-38: Makefile targets judgment-up and judgment-down invoke the script
ok 1014 unit: unknown subcommand is a usage error
ok 1015 unit: up kills its own process and fails cleanly when health never answers
ok 1016 unit: up default-exports PYTORCH_CUDA_ALLOC_CONF=expandable_segments:True to the server
ok 1017 unit: a pre-set PYTORCH_CUDA_ALLOC_CONF reaches the server unchanged (override respected)
ok 1018 unit: up fail-fasts when the server process dies — exits before the timeout, dumps the log tail, cleans PID files
ok 1019 AC-034-12: healthy local backend is recorded, exit 0, one probe request
ok 1020 AC-034-13: backend down prints exactly one warning and exits 0
ok 1021 AC-034-14: unset backend or hosted-unconfigured is silent
ok 1022 AC-034-15: --require-judgment or JUDGMENT_REQUIRED=1 turns a failed probe hard
ok 1023 AC-034-16: probe result is cached; a second run within TTL does not re-probe
ok 1024 AC-034-17: /spec runs the preflight first before invoking spec-specifier
ok 1025 AC-034-18: /build runs the preflight first via run-spec-build.sh
ok 1026 AC-034-19: a preflight warning never halts stage delegation
ok 1027 AC-034-20: exit 10 runs the stock applicability check, never BLOCKED
ok 1028 AC-034-21: an ambiguous answer still blocks
ok 1029 AC-034-22: run and skip answers are unchanged
ok 1030 AC-034-23: spec-ux telemetry records fallback plus a reason and admits truncation
ok 1031 AC-034-24: ci-triage exit 10 runs the stock classification unchanged
ok 1032 AC-034-25: ci-triage exit-10 telemetry records a reason
ok 1033 AC-034-26: reports liveness with pid and port, or stopped
ok 1034 AC-034-27: reports payload fitness for small and cap-sized probes
ok 1035 AC-034-28: a failing max-size probe is reported, not a crash
ok 1036 AC-034-29: setup lists make judgment-up as step 0, optional-but-recommended
ok 1037 AC-034-30: typed-judgment layer documents the contract and the new surface
ok 1038 AC-034-31: ADR records the contract change and the index is updated
ok 1039 AC-034-32: no consumer maps exit 10 to BLOCKED
ok 1040 AC-034-33: new tests run offline with no live backend required
ok 1041 lint-outbox-schema: tree with no outbox table warns and exits 0
ok 1042 lint-outbox-schema: outbox table missing required columns exits 1 with a violation count
ok 1043 lint-outbox-schema: full outbox schema passes columns, partial index and cleanup
ok 1044 lint-outbox-schema: Python Alembic outbox migration with all columns + partial index passes
ok 1045 lint-outbox-schema: Python Alembic outbox migration missing a column and the partial index exits 1
ok 1046 lint-outbox-schema: Rust sqlx outbox migration with all columns + partial index passes
ok 1047 lint-outbox-schema: Rust sqlx outbox migration missing the partial index exits 1
ok 1048 lint-outbox-schema: Rust sqlx outbox migration missing a required column exits 1
ok 1049 media-agents: every agent file exists
ok 1050 media-agents: the default agent set carries no media agent (ADR 0018)
ok 1051 media-agents: description and mode frontmatter, no pinned model
ok 1052 media-agents: deny git push and rm -rf in the permission block
ok 1053 media-agents: each agent references the backend contract
ok 1054 media-agents: no vendor-specific token in agents, docs, or contract example
ok 1055 media-agents: contract example parses and carries every core operation
ok 1056 media-agents: smoke-media.mjs exits 0 with the expected OK lines
ok 1057 media-agents: install survives dangling symlinks in the config dir
ok 1058 media-agents: install writes the tree, is idempotent, keeps user config, uninstall reverses
ok 1059 model-env.selftest: exits 0 and reports every case passing
ok 1060 model-env.selftest: reports a non-zero assertion count and zero failures
ok 1061 model-env.selftest: gitignore check takes the ignored path, not the could-not-run path
ok 1062 model-env.vars: the var roster and the agent roster are the same length
ok 1063 model-env.vars: every agent in the roster maps to its own SPEC_*_MODEL var, in order
ok 1064 model-env.vars: an unknown agent maps to the empty string
ok 1065 model-env.vars: spec-builder maps to SPEC_BUILDER_MODEL
ok 1066 model-env.vars: every plus-tier agent is also a member of the agent roster
ok 1067 AC-049-05 — Stage 5b dry-run validates preconditions and plans commits, push, and draft PR
ok 1068 AC-049-06 — Stage 5d archives the spec and commits archive plus runs.jsonl
ok 1069 AC-049-07 — Repush mode pushes a Phase 2 CI fix without creating a duplicate PR
ok 1070 AC-049-08 — Refuses main, master, or any non-spec/NNN-slug branch
ok 1071 AC-049-09 — Refuses missing or non-green 30-report.md or missing mutation evidence
ok 1072 AC-049-10 — Enforces T3 prohibitions against force-push, merge, tag, and branch deletion
ok 1073 unit: open-spec-pr rejects missing stage or unknown stage
ok 1074 unit: repush accepts an archived spec (docs/changes/<slug>.md) while 5b/5d still require 30-report.md
ok 1075 unit: open-spec-pr runs the goal-contract gate for 12-goal specs
ok 1076 AC-045-06-01 — all gates green in live mode
ok 1077 AC-045-06-02 — the human tier is not eligible
ok 1078 AC-045-06-03 — the blocked tier is not eligible
ok 1079 AC-045-06-04 — the override tier is never auto-merged
ok 1080 AC-045-06-05 — a findings verdict is not eligible
ok 1081 AC-045-06-06 — a missing verdict is not eligible
ok 1082 AC-045-06-07 — workflow changes are excluded
ok 1083 AC-045-06-08 — agent and gate-script changes are excluded
ok 1084 AC-045-06-09 — auth and secret code is excluded
ok 1085 AC-045-06-10 — database migrations are excluded
ok 1086 AC-045-06-11 — dependency changes are excluded
ok 1087 AC-045-06-12 — report-only mode reports instead of merging
ok 1088 AC-045-06-13 — an exclusion outranks report-only mode
ok 1089 AC-045-06-14 — an invalid mode is a usage error
ok 1090 AC-045-06-15 — a missing required input is a usage error
ok 1091 AC-045-06-16 — the predicate has no repository identity
ok 1092 AC-045-06-17 — size failure outranks an exclusion
ok 1093 predicate: text output carries exactly one line per key
ok 1094 predicate: an out-of-domain size tier is a usage error
ok 1095 predicate: an empty changed-files list has no exclusion
ok 1096 predicate: an empty exclusion value never wins over a real match
ok 1097 predicate: a dotenv file is an auth/secret exclusion
ok 1098 predicate: a versioned SQL migration is a db_migration exclusion
ok 1099 predicate: a lockfile is a dependency_manifest exclusion
ok 1100 predicate: comments-file - style stdin is not required, a path is
ok 1101 AC-045-09-01 — armed notification mentions owners and states the gates
ok 1102 AC-045-09-02 — would-merge notification names report-only mode
ok 1103 AC-045-09-03 — blocked-by-exclusion notification asks for a human
ok 1104 AC-045-09-04 — no CODEOWNERS file falls back to the repository owner
ok 1105 AC-045-09-05 — every body carries the idempotency marker
ok 1106 AC-045-09-06 — the workflow suppresses duplicate notifications
ok 1107 notification: a missing --outcome is a usage error
ok 1108 notification: an unknown outcome is a usage error
ok 1109 notification: team handles are neither invented nor expanded
ok 1110 notification: every distinct individual handle is mentioned once
ok 1111 notification: an absent CODEOWNERS path falls back to the owner
ok 1112 notification: the body carries no secret-shaped value
ok 1113 AC-045-05-01 — a pass for the head is accepted
ok 1114 AC-045-05-02 — findings fail the check
ok 1115 AC-045-05-03 — no comment for the head is missing
ok 1116 AC-045-05-04 — a missing verdict line is malformed
ok 1117 AC-045-05-05 — verdict values are case-sensitive
ok 1118 AC-045-05-06 — multiple verdict lines are malformed
ok 1119 AC-045-05-07 — the latest comment wins
ok 1120 AC-045-05-08 — a newer findings comment supersedes an older pass
ok 1121 verdict parser: an empty comments document is missing, never a pass
ok 1122 verdict parser: a missing --head-sha is a usage error
ok 1123 verdict parser: an unknown flag is a usage error
ok 1124 verdict parser: comments-file - reads stdin
ok 1125 verdict parser: trailing whitespace after the value is trimmed
ok 1126 verdict parser: a marker for another head never authorizes this head
ok 1127 verdict parser: a comment without the marker is ignored
ok 1128 AC-045-01-01 — ADR exists at the next free number
ok 1129 AC-045-01-02 — native auto-merge is the merge authority
ok 1130 AC-045-01-03 — Never-list distinction recorded
ok 1131 AC-045-01-04 — PR-only flow preserved
ok 1132 AC-045-01-05 — scope-lock reversal is narrow
ok 1133 AC-045-01-06 — index row added
ok 1134 AC-045-04-01 — the contract names both verdict lines
ok 1135 AC-045-04-02 — the verdict matches the findings count
ok 1136 AC-045-04-03 — omission is fail-closed, not a silent pass
ok 1137 AC-045-04-04 — Reviewed-SHA is unchanged
ok 1138 AC-045-04-05 — scope lock and permission block are unchanged
ok 1139 AC-045-04-06 — the existing review checks stay green
ok 1140 AC-045-07-01 — both workflows are callable reusables
ok 1141 AC-045-07-02 — the size job evaluates labels, timeline, and the diff
ok 1142 AC-045-07-03 — the verdict job fails closed
ok 1143 AC-045-07-04 — only the pinned standards revision is executed
ok 1144 AC-045-07-05 — permissions are read-only
ok 1145 AC-045-07-06 — an authorized override turns a failure into a pass
ok 1146 AC-045-07-07 — the check workflows never write
ok 1147 AC-045-08-01 — the auto-merge workflow is a callable reusable
ok 1148 AC-045-08-02 — size and verdict are re-verified before arming
ok 1149 AC-045-08-03 — mode is report unless the value is exactly live
ok 1150 AC-045-08-04 — live mode arms native auto-merge with squash
ok 1151 AC-045-08-05 — report mode never merges
ok 1152 AC-045-08-06 — auto-merge must be enabled on the repository
ok 1153 AC-045-08-07 — there is no per-repository allowlist
ok 1154 AC-045-08-08 — permissions are split by job
ok 1155 AC-045-08-09 — the caller wires three pinned jobs
ok 1156 AC-045-08-10 — the decision comment is idempotent per head
ok 1157 AC-045-08-11 — PR head code is never executed
ok 1158 AC-045-10-01 — both flags are documented and parsed
ok 1159 AC-045-10-02 — the size flag emits only the size job
ok 1160 AC-045-10-03 — the auto-merge flag emits all three jobs
ok 1161 AC-045-10-04 — both flags emit each job once
ok 1162 AC-045-10-05 — the default output is unchanged
ok 1163 AC-045-10-06 — GitLab warns and emits nothing
ok 1164 AC-045-10-07 — both platforms emits on GitHub and warns for GitLab
ok 1165 AC-045-10-08 — the bootstrap catalog carries both capabilities
ok 1166 AC-045-10-09 — summary documents the setting and asks for no secret
ok 1167 AC-045-11-01 — the deliverable check passes on the compliant tree
ok 1168 AC-045-11-02 — the deliverable check fails on a broken tree
ok 1169 AC-045-11-03 — self-CI runs the deliverable check and the script tests
ok 1170 AC-045-11-04 — this repository self-hosts both PR gates
ok 1171 AC-045-11-05 — this repository rolls out report-only first
ok 1172 AC-045-11-06 — every scenario is traced
ok 1173 AC-045-12-01 — AGENTS.md states the auto-merge rule
ok 1174 AC-045-12-02 — GIT_WORKFLOW documents tiers and override
ok 1175 AC-045-12-03 — CI_CD documents the workflows and settings
ok 1176 AC-045-12-04 — branch protection lists the contexts and prerequisites
ok 1177 AC-045-12-05 — behavior is identical in every wired repo
ok 1178 AC-045-12-06 — the setting is documented once and no agent merge is described
ok 1179 AC-045-12-07 — review keys stay optional, the verdict check becomes required
ok 1180 AC-045-02-01 — additions and deletions are summed
ok 1181 AC-045-02-02 — lockfiles are excluded
ok 1182 AC-045-02-03 — generated code is excluded by path
ok 1183 AC-045-02-04 — generated code is excluded by content marker
ok 1184 AC-045-02-05 — snapshot files are excluded
ok 1185 AC-045-02-06 — a pure file deletion is excluded
ok 1186 AC-045-02-07 — a file that only lost lines still counts
ok 1187 AC-045-02-08 — binary entries contribute zero
ok 1188 AC-045-02-09 — a rename is counted once
ok 1189 AC-045-02-10 — an empty diff counts zero
ok 1190 AC-045-03-01 — exactly 200 lines is the auto-merge tier
ok 1191 AC-045-03-02 — 201 lines requires a human
ok 1192 AC-045-03-03 — exactly 400 lines still requires a human
ok 1193 AC-045-03-04 — 401 lines fails the check
ok 1194 AC-045-03-05 — zero changed lines is the auto-merge tier
ok 1195 AC-045-03-06 — override label is ignored below the 400 threshold
ok 1196 AC-045-03-07 — 401 lines without the label is blocked
ok 1197 AC-045-03-08 — an authorized override passes but never auto-merges
ok 1198 AC-045-03-09 — an unauthorized override does not pass
ok 1199 AC-045-03-10 — no CODEOWNERS file falls back to the repo owner
ok 1200 size gate: missing inputs is a usage error, never a pass
ok 1201 size gate: an unknown flag is a usage error
ok 1202 size gate: an unknown --format value is a usage error
ok 1203 size gate: a missing diff file is an input error
ok 1204 size gate: text output carries exactly one line per key
ok 1205 size gate: JSON output carries the same keys
ok 1206 size gate: identical inputs produce byte-identical output
ok 1207 size gate: a rename destination inside generated/ is excluded
ok 1208 size gate: a plain rename path counts once using its destination
ok 1209 size gate: a team handle never authorizes the override
ok 1210 size gate: --base/--head computes the same count as explicit files
ok 1211 record-gate-run: no record exits 1 and says the record must be a JSON object
ok 1212 record-gate-run: a valid record exits 0 and appends exactly one line
ok 1213 record-gate-run: a missing required field exits 1 naming the field and appends nothing
ok 1214 record-gate-run: an out-of-range outcome exits 1 naming the allowed values
ok 1215 AC-035-28 — the optional autopilot fields are accepted and appended unchanged
ok 1216 AC-035-29 — invalid autopilot field values are rejected, naming the field, appending nothing
ok 1217 unit — --tier mvp plus the default risk skips without invoking the tool
ok 1218 unit — --tier mvp --risk high runs the scoped pass
ok 1219 unit — an unknown tier runs and is never recorded as a skip
ok 1220 unit — a production and a multi-service tier both run
ok 1221 unit — a failing score preserves exit 1 and writes verdict FAIL
ok 1222 unit — the default threshold is 80 and the default budget is 900
ok 1223 unit — invalid tier or risk is a usage failure (exit 3), never a skip
ok 1224 unit — an existing flag keeps working (--threshold overrides the score bar)
ok 1225 AC-049-11 — Happy path executes stages and gates in deterministic order
ok 1226 AC-049-12 — Missing 10-tasks.md or 20-acceptance/ halts in normal mode and runs Stage 1 in autopilot
not ok 1227 AC-049-13 — Phase 1 local gate failure caps at 3 rounds and blocks PR creation
# (in test file scripts/tests/run-spec-build.bats, line 160)
#   `[ "$retry_count" -eq 3 ]' failed
not ok 1228 AC-049-14 — Phase 2 post-PR CI failure caps at 3 rounds independent of Phase 1
# (in test file scripts/tests/run-spec-build.bats, line 203)
#   `[ "$(grep -c 'PHASE=1 ' "$CALL_LOG")" -eq 2 ]' failed
ok 1229 AC-049-15 — Phase 3 deploy verification waits for Phase 2 green and caps at 3 rounds
ok 1230 AC-049-16 — Autopilot records decisions, writes morning report, and halts queue on hard stop
ok 1231 unit: run-spec-build fails when --require-judgment is set and preflight fails
ok 1232 unit: run-spec-build passes --tier and --risk to run-mutation.sh (defaulting to mvp and standard)
ok 1233 builder runs opencode --standalone and logs the resolved model
ok 1234 SPEC_OPENCODE_SERVER switches to --server
ok 1235 unset SPEC_BUILDER_MODEL fails fast without invoking opencode
ok 1236 test_helper md_section: a level-2 heading stops at the next level-2 heading
ok 1237 test_helper md_section: an explicit max-level also stops at a deeper heading
ok 1238 test_helper md_section: a level-3 heading stops at its parent level-2 heading
ok 1239 test_helper md_section: an absent heading exits 1 with no output
ok 1240 AC-028-21: model.local.env.example has commented typed-judgment entries incl. 0.6 default
ok 1241 AC-028-22: agent.local.env.example has a commented JUDGMENT_API_KEY entry
ok 1242 AC-028-23: every JUDGMENT_* line in both examples is commented out
ok 1243 AC-028-24: no literal typed-judgment endpoint or model id in tracked docs outside config/ okf/ specs/
ok 1244 AC-028-25: check-model-env.sh still passes with the new config entries
ok 1245 AC-028-26: ci-triage exit-0 path sets class from typed answer and records fallback-false fields
ok 1246 AC-028-27: ci-triage exit-10 path runs the existing LLM classification unchanged with judgment_fallback true
ok 1247 AC-028-28: ci-triage state JSON carries failed_log_excerpt, changed_files, prior_state_entries
ok 1248 AC-028-29: ci-triage asks exactly one Choice question with the four classes and decision-guide rubrics
ok 1249 AC-028-30: ci-triage allowed-tools includes Bash(scripts/typed-judgment.sh:*)
ok 1250 AC-028-31: ci-triage fast-path is skipped entirely when credentials are absent (stock behavior unchanged)
ok 1251 AC-028-32: spec-ux maps answer run to proceeding with the design skill
ok 1252 AC-028-33: spec-ux maps answer skip to the SKIPPED output
ok 1253 AC-028-34: spec-ux maps answer ambiguous to BLOCKED with one LLM-formulated question
ok 1254 AC-028-35: spec-ux routes exit 10 (low confidence) to the stock applicability check
ok 1255 AC-028-36: spec-ux records a fallback reason on exit 10 and never blocks
ok 1256 AC-028-37: the design procedure calls scripts/typed-judgment.sh (agent retired into the skill)
ok 1257 AC-028-38: spec-ux fast-path is skipped entirely when credentials are absent (stock behavior unchanged)
ok 1258 AC-028-39: spec-ux records per-call telemetry fields judgment answer confidence latency_ms tokens fallback
ok 1259 AC-028-32b: spec-ux sends exactly one Choice question with options run skip ambiguous over the full informal+tasks content
ok 1260 AC-028-40: ADR 0004 exists and carries every templates/ADR.md section heading
ok 1261 AC-028-41: ADR 0004 records opt-in, replace-with-fallback, 0.6 threshold, daily cap, T0 tier, unchanged gate authority
ok 1262 AC-028-42: ADR README indexes 0004-typed-judgment-layer with a one-line entry
ok 1263 AC-028-43: SPEC_PIPELINE.md has a Typed-judgment layer section with the exit-code contract and stock-procedure rule
ok 1264 AC-028-43b: SPEC_PIPELINE.md typed-judgment section carries no endpoint URLs or provider/model ids
ok 1265 AC-028-44: LOOP_ENGINEERING.md notes the typed-judgment fast-path for loop-triage classification (future phase)
ok 1266 AC-028-44b: LOOP_ENGINEERING.md typed-judgment note carries no endpoint URLs
ok 1267 AC-028-45: when-to-use-typesafe.md exists with decision matrix, primitives cheat-sheet, cookbook pointers, jaggedness caveat
ok 1268 AC-028-46: okf/index.md links when-to-use-typesafe.md
ok 1269 AC-028-47: okf/log.md has a typed-judgment layer entry
ok 1270 AC-028-48: product name TypeSafe appears only in okf/ and config/ among tracked md outside specs/
ok 1271 AC-028-49: typed-judgment.bats exists and loads test_helper
ok 1272 AC-028-50: typed-judgment.bats passes fully offline — all tests green with no credentials configured and no network
ok 1273 AC-028-51: typed-judgment.bats names tests for key-unset, url-unset exit 10
ok 1274 AC-028-52: typed-judgment.bats names tests for daily cap reached and not-reached
ok 1275 AC-028-53: typed-judgment.bats names tests for HTTP 401 422 429 529 and network failure
ok 1276 AC-028-54: typed-judgment.bats names tests for fixture parsing and confidence threshold both ways
ok 1277 AC-028-55: typed-judgment.bats names a test for dry-run mode
ok 1278 AC-028-56: typed-judgment.bats injects the fake curl stub and never targets a real host
ok 1279 AC-029-01: spike report exists with per-candidate sections and measured fields
ok 1280 AC-029-02: spike declares exactly one winner and one runner-up with rationale
ok 1281 AC-029-03: spike states recommended JUDGMENT_MIN_CONFIDENCE in (0,1) with method
ok 1282 AC-029-04: spike records the serving recipe (command, port, model id, process count)
ok 1283 AC-029-05: spike records the wire-compatibility result
ok 1284 AC-029-06: every candidate after the winner has a one-line skip reason
ok 1285 AC-029-21: the 66 spec-028 test names survive untouched in both suites
ok 1286 AC-029-40: model.local.env.example gains commented JUDGMENT_BACKEND with values and default
ok 1287 AC-029-41: model.local.env.example gains the local URL example with the spike port
ok 1288 AC-029-42: model.local.env.example carries the recalibrated threshold and method, matching the spike report
ok 1289 AC-029-43: existing hosted config lines preserved verbatim
ok 1290 AC-029-44: agent.local.env.example notes key optionality for the local backend
ok 1291 AC-029-45: no secrets in the updated tracked files
ok 1292 AC-029-50: ADR 0005 exists with every templates/ADR.md section heading
ok 1293 AC-029-51: ADR documents the billing-constraint change
ok 1294 AC-029-52: ADR documents backend semantics and the optionality guarantee
ok 1295 AC-029-53: ADR spike-summary section carries measured numbers matching the report
ok 1296 AC-029-54: ADR states the recalibrated threshold and method, matching report and config
ok 1297 AC-029-55: ADR extends ADR 0004 and does not supersede anything
ok 1298 AC-029-56: ADR README indexes 0005
ok 1299 AC-029-57: provider names appear in ADR 0005 only from the spike-evidence section on
ok 1300 AC-029-60: SPEC_PIPELINE typed-judgment section mentions the local backend, provider-agnostic
ok 1301 AC-029-61: LOOP_ENGINEERING mentions the local backend option, provider-agnostic
ok 1302 AC-029-62: OKF when-to-use-typesafe.md gains a Local backends section that may name products
ok 1303 AC-029-63: okf/log.md gains a local-judgment-backend entry
ok 1304 AC-029-64: no provider names in agents/, skills/, or general docs/
ok 1305 AC-029-65: orchestration references still resolve
ok 1306 AC-029-66: docs content contract (local mentions in pipeline + loop docs, OKF heading)
ok 1307 AC-029-70: E2E addendum records answers per question shape (or a documented skip)
ok 1308 AC-029-71: E2E records the local-vs-LLM-fallback comparison (or the skip)
ok 1309 AC-029-72: skip-with-reason entry exists when the server was unavailable
ok 1310 AC-029-73: E2E telemetry lines carry the spec-028 run-log fields
ok 1311 AC-029-74: consumer-file deltas are documented by the in-flight spec
ok 1312 unit: judgment-local-up.sh exists, is executable, parameterized per spike report
ok 1313 unit: typed-judgment.sh defines the local default alias citing the spike report
ok 1314 unit: scripts/tests/judgment-local-up.bats names the up/down/status/health scenarios
ok 1315 unit: typed-judgment.bats names the backend-switch scenarios
ok 1316 AC-029-46: content-contract tests verify the config presence (backend switch, local URL, threshold comment)
ok 1317 AC-029-58: content-contract verifies ADR 0005 exists with the four required sections
ok 1318 AC-028-01: successful API call returns normalized JSON and exits 0
ok 1319 AC-028-02: JUDGMENT_API_KEY unset exits 10 without any HTTP request
ok 1320 AC-028-03: JUDGMENT_API_URL unset exits 10 without any HTTP request
ok 1321 AC-028-04: JUDGMENT_API_KEY empty string exits 10 without any HTTP request
ok 1322 AC-028-05: HTTP 401 on every attempt exits 10 after at most 3 attempts
ok 1323 AC-028-06: HTTP 422 on every attempt exits 10 after at most 3 attempts
ok 1324 AC-028-07: HTTP 429 on every attempt exits 10 after at most 3 attempts
ok 1325 AC-028-08: HTTP 529 on every attempt exits 10 after at most 3 attempts
ok 1326 AC-028-09: HTTP 429 then HTTP 200 succeeds on second attempt with exit 0
ok 1327 AC-028-10: network failure on every attempt exits 10 after at most 3 attempts
ok 1328 AC-028-11: confidence 0.55 below threshold 0.6 exits 10
ok 1329 AC-028-12: confidence exactly at threshold 0.6 exits 0
ok 1330 AC-028-13: daily cap reached exits 10 without any HTTP request
ok 1331 AC-028-14: daily cap not reached proceeds and increments counter to 100
ok 1332 AC-028-15: API key never appears in stdout or stderr on HTTP 401
ok 1333 AC-028-16: state payload truncated to 200 chars in diagnostic output
ok 1334 AC-028-17: state payload read from file via --state-file reaches request body
ok 1335 AC-028-18: state payload read from stdin reaches request body
ok 1336 AC-028-19: --dry-run prints request body, exits 0, makes no HTTP request
ok 1337 AC-028-20: default minimum confidence is 0.6 when JUDGMENT_MIN_CONFIDENCE unset
ok 1338 unit: HTTP 200 with unparseable JSON body exits 10 (fallback, not crash)
ok 1339 unit: response missing answers for a requested question id exits 10
ok 1340 unit: low-confidence exit 10 still prints the normalized answer (telemetry)
ok 1341 unit: missing --questions is a usage error exiting 2
ok 1342 unit: JSON state payload is embedded as JSON (not stringified)
ok 1343 unit: JUDGMENT_MODEL unset on a live call is a usage error exiting 2
ok 1344 unit: successful HTTP 200 increments the daily counter even above the cap check
ok 1345 AC-029-10: backend unset preserves hosted behavior (auth header, exit 0)
ok 1346 AC-029-11: backend=hosted is byte-identical to unset (headers and body)
ok 1347 AC-029-12: local backend without API key sends no Authorization header
ok 1348 AC-029-13: local backend with API key sends Bearer auth header
ok 1349 AC-029-14: local backend without URL exits 10 with no HTTP request
ok 1350 AC-029-15: invalid backend value is a usage error exiting 2 with diagnostic
ok 1351 AC-029-16: local backend parses the Kev response shape (latency_ms per answer)
ok 1352 AC-029-17: local backend parses the CLM response shape (billing_units ignored, latency client-measured)
ok 1353 AC-029-18: local backend server down exits 10 after at most 3 attempts
ok 1354 AC-029-19: local backend daily cap exits 10 with no request and no increment
ok 1355 AC-029-20: local backend low confidence prints the answer and exits 10
ok 1356 unit: backend empty string is treated as hosted
ok 1357 unit: hosted backend still requires JUDGMENT_MODEL (exit 2 on live call)
ok 1358 unit: hosted backend still requires JUDGMENT_API_KEY (exit 10 fallback)
ok 1359 unit: local backend without JUDGMENT_MODEL sends the backend default alias
ok 1360 unit: local backend honors an explicit JUDGMENT_MODEL override
ok 1361 unit: dry-run in local mode prints the default alias without a live call
ok 1362 wire: choice-shaped response with no answer field normalizes answer, exits 0
ok 1363 wire: noul-shaped response without confidence exits 0, answer is the probability
ok 1364 wire: noul at 0.5 exits 0 — the confidence gate skips null confidences by design
ok 1365 wire: score-shaped response exits 0 with answer the numeric score
ok 1366 wire: usage carried only at the response top level populates per-question usage (input/output shape)
ok 1367 wire: top-level usage of the total_tokens shape populates per-question usage too
ok 1368 wire: per-answer usage wins over the top-level usage; no top-level usage keeps hosted behavior
ok 1369 wire: mixed choice+noul request — low choice confidence exits 10 with BOTH answers printed
ok 1370 wire: answer object with none of answer/choice/noul/score is incomplete, exits 10
ok 1371 wire: non-numeric confidence is invalid, exits 10
ok 1372 unit: noul 0.0 and score 0 survive the alias chain — zero is truthy in jq
ok 1373 AC-034-01: unconfigured wrapper falls back with reason unconfigured
ok 1374 AC-034-02: unreachable backend falls back with reason unreachable
ok 1375 AC-034-03: daily cap exceeded falls back with reason error and no request
ok 1376 AC-034-04: below-threshold confidence falls back with reason error
ok 1377 AC-034-05: reason line never leaks the key or an untruncated state
ok 1378 AC-034-06: under-cap state is sent byte-identical with no overflow reason
ok 1379 AC-034-07: over-cap state is truncated head + marker + tail, still sent, exit 0
ok 1380 AC-034-08: truncation is deterministic across invocations
ok 1381 AC-034-09: cap defaults to 12288, honours the env var, and the flag wins
ok 1382 AC-034-10: --dry-run prints the truncated body, never the full state
ok 1383 AC-034-11: non-JSON string state over the cap is truncated as a string
ok 1384 unit: invalid --max-state-bytes values are usage errors (exit 2, no request)
ok 1385 unit: invalid JUDGMENT_MAX_STATE_BYTES is a usage error (exit 2)
ok 1386 unit: a cap smaller than the marker still never exceeds the cap
ok 1387 unit: state exactly at the cap is not truncated and emits no reason
ok 1388 unit: successful under-cap call writes no reason line at all
ok 1389 AC-044-01-01: help lists the three modes and the five exit codes
ok 1390 AC-044-01-02: print-config emits exactly one JSON object with the contract keys
ok 1391 AC-044-01-03: print-config is inert (no request, no artifacts directory)
ok 1392 AC-044-01-04: flag beats environment beats default
ok 1393 AC-044-01-05: an unknown flag is a usage error with empty stdout
ok 1394 AC-044-01-06: an invalid mode is a usage error naming the accepted values
ok 1395 AC-044-01-07: --max-sentences accepts only integers of at least one
ok 1396 AC-044-01-08: narrate and control require a parent session
ok 1397 AC-044-01-09: narrate rejects audio input before any socket or child
ok 1398 AC-044-01-10: ledger records carry the schema, contiguous seq and no clock or pid
ok 1399 AC-044-02-01: merge commands are blocked with rule merge
ok 1400 AC-044-02-02: tag creation is blocked with rule tag
ok 1401 AC-044-02-03: pushing to a protected branch is blocked with rule push-main
ok 1402 AC-044-02-04: force-push is blocked with rule force-push
ok 1403 AC-044-02-05: branch deletion is blocked with rule delete-branch
ok 1404 AC-044-02-06: gate-threshold edits are blocked
ok 1405 AC-044-02-07: secret creation and rotation are blocked
ok 1406 AC-044-02-08: writes outside the repository are blocked
ok 1407 AC-044-02-09: git scaffolding is blocked with rule git-init
ok 1408 AC-044-02-10: matching normalises case and whitespace
ok 1409 AC-044-02-11: read-only intents need no confirmation
ok 1410 AC-044-02-12: unclassified intents require confirmation
ok 1411 AC-044-02-13: classification is pure and the module imports no fs or network
ok 1412 AC-044-03-01: a blocked action is never sent
ok 1413 AC-044-03-02: no flag overrides a never-list refusal
ok 1414 AC-044-03-03: one reply path, and the guard runs first
ok 1415 AC-044-03-04: mutating tools need terminal confirmation
ok 1416 AC-044-03-05: read-only tools may be answered by voice
ok 1417 AC-044-03-06: a policy refusal is a distinguishable exit
ok 1418 AC-044-04-01: self-check works without optional packages
ok 1419 AC-044-04-02: silent engine writes a valid WAV
ok 1420 AC-044-04-03: event order is start, chunk, done and the worker stays alive
ok 1421 AC-044-04-04: a bad request does not kill the worker
ok 1422 AC-044-04-05: a cancel request stops the utterance
ok 1423 AC-044-04-06: SIGINT cancels and exits cleanly
ok 1424 AC-044-04-07: a missing Pocket TTS runtime exits 3
ok 1425 AC-044-04-08: duration arithmetic is exact
ok 1426 AC-044-04-09: the worker is file-only
ok 1427 AC-044-05-01: split on terminators and retain them
ok 1428 AC-044-05-02: decimals are not boundaries
ok 1429 AC-044-05-03: abbreviations are not boundaries
ok 1430 AC-044-05-04: question and exclamation boundaries need no capital
ok 1431 AC-044-05-05: the sentence cap wins
ok 1432 AC-044-05-06: the time cap wins when reached first
ok 1433 AC-044-05-07: the first sentence is always spoken whole
ok 1434 AC-044-05-08: deferred windows drain to empty
ok 1435 AC-044-05-09: streaming emits each sentence exactly once
ok 1436 AC-044-06-01: parent assistant text is spoken
ok 1437 AC-044-06-02: subtask chatter is suppressed
ok 1438 AC-044-06-03: foreign sessions and user parts are suppressed
ok 1439 AC-044-06-04: growing parts yield only the delta
ok 1440 AC-044-06-05: one request per prompt with the verbatim text
ok 1441 AC-044-06-06: one request per reply on the documented path
ok 1442 AC-044-06-07: upstream failure is bounded and loud
ok 1443 AC-044-06-08: stream reconnect is bounded
ok 1444 AC-044-06-09: dry run sends nothing
ok 1445 AC-044-06-10: the fake server prints LISTENING, records, and exits 0 on SIGTERM
ok 1446 AC-044-07-01: two tones produce exactly two utterances
ok 1447 AC-044-07-02: leading and trailing silence produce no extra utterance
ok 1448 AC-044-07-03: a short blip is dropped
ok 1449 AC-044-07-04: long speech is force-split
ok 1450 AC-044-07-05: device mode spawns arecord and reuses the endpointing path
ok 1451 AC-044-07-06: missing arecord is a dependency exit with no ledger
ok 1452 AC-044-07-07: file mode spawns nothing
ok 1453 AC-044-07-08: fixtures are deterministic
ok 1454 AC-044-08-01: engine precedence
ok 1455 AC-044-08-02: an unknown engine is a usage error
ok 1456 AC-044-08-03: file transcripts map by index
ok 1457 AC-044-08-04: missing transcript lines are skipped
ok 1458 AC-044-08-05: blank transcripts produce no prompt
ok 1459 AC-044-08-06: no cloud path exists
ok 1460 AC-044-08-07: a missing engine runtime exits 3 before reading audio
ok 1461 AC-044-08-08: documentation matches the single source of truth
ok 1462 AC-044-09-01: the file sink numbers sequentially
ok 1463 AC-044-09-02: existing files are never overwritten
ok 1464 AC-044-09-03: file mode spawns no child process
ok 1465 AC-044-09-04: device mode plays through ffplay
ok 1466 AC-044-09-05: missing ffplay is a dependency exit
ok 1467 AC-044-09-06: cancellation stops playback promptly
ok 1468 AC-044-09-07: a new utterance supersedes the old one
ok 1469 AC-044-10-01: narrate never captures and never transcribes
ok 1470 AC-044-10-02: budget and parent-only filtering end to end
ok 1471 AC-044-10-03: the operator can ask for the rest
ok 1472 AC-044-10-04: requesting more after exhaustion is recorded
ok 1473 AC-044-10-05: stop cancels the current utterance and the process continues
ok 1474 AC-044-10-06: SIGINT exits cleanly, twice forces exit
ok 1475 AC-044-10-07: non-interactive stdin never blocks
ok 1476 AC-044-11-01: two utterances become two prompts and two replies
ok 1477 AC-044-11-02: turns increment and stay contiguous
ok 1478 AC-044-11-03: an empty transcript sends nothing
ok 1479 AC-044-11-04: the reply budget applies and more resumes it
ok 1480 AC-044-11-05: a missing session is created with the concierge agent
ok 1481 AC-044-11-06: device capture without a device fails loudly
ok 1482 AC-044-12-01: control is opt-in
ok 1483 AC-044-12-02: questions surface numbered options
ok 1484 AC-044-12-03: answers by number or label
ok 1485 AC-044-12-04: unmatched answers re-prompt once and then stay pending
ok 1486 AC-044-12-05: free-text questions send the transcript verbatim
ok 1487 AC-044-12-06: read-only permissions are answerable by voice
ok 1488 AC-044-12-07: mutating permissions wait for the terminal
ok 1489 AC-044-12-08: declined or abandoned confirmations send nothing
ok 1490 AC-044-12-09: blocked permissions are refused and not overridable
ok 1491 AC-044-12-10: slash prompts need terminal confirmation
ok 1492 AC-044-13-01: the agent lives outside the default agent set
ok 1493 AC-044-13-02: frontmatter shape
ok 1494 AC-044-13-03: no pinned model
ok 1495 AC-044-13-04: read-only permissions are structural
ok 1496 AC-044-13-05: the prompt states its limits
ok 1497 AC-044-13-06: the governance row is present and T0
ok 1498 AC-044-13-07: the model-pin gate is not weakened
ok 1499 AC-044-14-01: install writes the complete tree
ok 1500 AC-044-14-02: re-running is idempotent
ok 1501 AC-044-14-03: uninstall removes exactly what was installed
ok 1502 AC-044-14-04: dry run writes nothing
ok 1503 AC-044-14-05: a missing source aborts without partial copies
ok 1504 AC-044-14-06: no writes outside the config directory
ok 1505 AC-044-14-07: make targets exist
ok 1506 AC-044-14-08: smoke output is checkable
ok 1507 AC-044-14-09: smoke is offline and Python-optional
ok 1508 AC-044-15-01: every scenario is cited exactly once
ok 1509 AC-044-15-02: traceability passes
ok 1510 AC-044-15-03: no vacuous assertions
ok 1511 AC-044-15-04: the suite runs without the optional runtime
ok 1512 AC-044-15-05: the suite is hermetic
ok 1513 AC-044-15-06: temp fixtures come from the shared helper
ok 1514 AC-044-16-01: required sections exist
ok 1515 AC-044-16-02: the document does not overclaim duplex
ok 1516 AC-044-16-03: privacy and fallback are stated
ok 1517 AC-044-16-04: licensing and weights are stated
ok 1518 AC-044-16-05: never-list and exit codes match the code
ok 1519 AC-044-16-06: configuration matches print-config
ok 1520 AC-044-16-07: the ADR is recorded
ok 1521 AC-044-16-08: repo gates stay green and no weights are tracked

## Evidence: complexity gate

command: scripts/check-code-principles.sh
exit: 1
at: 2026-12-24T19:35:59Z

Checking design principles in: . (tier: mvp)

[0;32mPASS[0m Complexity/KISS (java): no violations found
[0;31mFAIL[0m Method body >20 lines (go): ./ci/templates/go-saga-lint.go:45:71:main:KISS_LINES=28
[0;31mFAIL[0m Method body >20 lines (go): ./ci/templates/go-saga-lint.go:101:124:checkCompensationPairs:KISS_LINES=25
[0;31mFAIL[0m Method body >20 lines (node): ./skills/hallmark/site/examples/cobalt-01/script.js:111:242::KISS_LINES=38
[0;32mPASS[0m Complexity/KISS (python): no violations found

--- DRY ---
[1;33mWARN[0m Possible duplication (3x identical 4-line block, first at ./ci/templates/eslint-saga-rules/saga-compensation.js:115): type: "problem", /docs: { /description: /meta: {
[1;33mWARN[0m Possible duplication (3x identical 4-line block, first at ./ci/templates/eslint-saga-rules/saga-compensation.js:132): schema: [], /}, /create(context) { /},
[1;33mWARN[0m Possible duplication (2x identical 4-line block, first at ./ci/templates/eslint-saga-rules/saga-compensation.js:133): }, /create(context) { /return { /schema: [],
[1;33mWARN[0m Possible duplication (2x identical 4-line block, first at ./ci/templates/eslint-saga-rules/saga-compensation.js:135): return { /CallExpression(node) { /if (!isSagaStepCall(node)) return; /create(context) {
[1;33mWARN[0m Possible duplication (2x identical 4-line block, first at ./ci/templates/archunit/OutboxArchRules.java:122): public boolean test(JavaClass javaClass) { /String name = javaClass.getSimpleName(); /return BROKER_SUFFIXES.stream().anyMatch(name::endsWith); /@Override
[1;33mWARN[0m Possible duplication (2x identical 4-line block, first at ./ci/templates/eslint-saga-rules/saga-compensation.js:242): node, /messageId: "directBrokerCall", /data: { name }, /context.report({
[1;33mWARN[0m Possible duplication (2x identical 4-line block, first at ./ci/templates/eslint-saga-rules/saga-compensation.js:243): messageId: "directBrokerCall", /data: { name }, /}); /node,
[1;33mWARN[0m Possible duplication (2x identical 4-line block, first at ./ci/templates/go-saga-lint.go:182): for _, file := range pkg.Files { /for _, decl := range file.Decls { /fn, ok := decl.(*ast.FuncDecl) /violations := 0
[1;33mWARN[0m Possible duplication (2x identical 4-line block, first at ./ci/templates/go-saga-lint.go:105): for _, decl := range file.Decls { /fn, ok := decl.(*ast.FuncDecl) /if !ok { /for _, file := range pkg.Files {
[1;33mWARN[0m Possible duplication (2x identical 4-line block, first at ./ci/templates/go-saga-lint.go:106): fn, ok := decl.(*ast.FuncDecl) /if !ok { /continue /for _, decl := range file.Decls {

--- YAGNI ---
[1;33mWARN[0m Empty method body (java): ./ci/templates/archunit/OutboxArchRules.java:30
[1;33mWARN[0m Empty method body (java): ./ci/templates/archunit/SagaArchRules.java:33
[0;32mPASS[0m YAGNI (go): no premature abstractions detected
[0;32mPASS[0m YAGNI (node): no premature abstractions detected
[0;32mPASS[0m YAGNI (python): no premature abstractions detected

--- SOLID ---
[0;31mFAIL[0m SRP: god file (java) — ./ci/templates/archunit/OutboxArchRules.java: 213 lines, 11 methods (threshold: 150 lines / 15 methods — split by responsibility)
[0;31mFAIL[0m SRP: god file (java) — ./ci/templates/archunit/SagaArchRules.java: 233 lines, 12 methods (threshold: 150 lines / 15 methods — split by responsibility)
[0;31mFAIL[0m SRP: god file (go) — ./ci/templates/go-saga-lint.go: 352 lines, 0 methods (threshold: 150 lines / 15 methods — split by responsibility)
[0;31mFAIL[0m SRP: god file (node) — ./ci/templates/eslint-saga-rules/saga-compensation.js: 292 lines, 8 methods (threshold: 150 lines / 15 methods — split by responsibility)
[0;31mFAIL[0m SRP: god file (node) — ./skills/hallmark/site/examples/cobalt-01/script.js: 242 lines, 9 methods (threshold: 150 lines / 15 methods — split by responsibility)
[0;31mFAIL[0m SRP: god file (python) — ./scripts/voice/tts-worker.py: 191 lines, 15 methods (threshold: 150 lines / 15 methods — split by responsibility)
[0;31mFAIL[0m SRP: stylesheet exceeds max file size (css) — ./skills/hallmark/site/examples/cobalt-01/styles.css: 989 lines (threshold: 200 lines — split stylesheet)
[0;31mFAIL[0m SRP: stylesheet exceeds max file size (css) — ./skills/hallmark/site/css/tokens.css: 1221 lines (threshold: 200 lines — split stylesheet)
[0;31mFAIL[0m SRP: stylesheet exceeds max file size (css) — ./skills/hallmark/site/_tests/05-tracejam-saas/style.css: 457 lines (threshold: 200 lines — split stylesheet)
[0;31mFAIL[0m SRP: stylesheet exceeds max file size (css) — ./skills/hallmark/site/_tests/03-maple-bakery/style.css: 240 lines (threshold: 200 lines — split stylesheet)
[0;32mPASS[0m SOLID-OCP (java): no large type-dispatch chains
[0;32mPASS[0m SOLID-OCP (go): no large type-dispatch chains
[0;32mPASS[0m SOLID-OCP (node): no large type-dispatch chains
[0;32mPASS[0m SOLID-OCP (python): no large type-dispatch chains
[0;32mPASS[0m SOLID-LSP (java): no heavy instanceof dispatch
[0;32mPASS[0m SOLID-LSP (node): no heavy instanceof dispatch
[0;32mPASS[0m SOLID-LSP (python): no heavy isinstance dispatch
[0;32mPASS[0m SOLID-ISP (java): no fat interfaces
[0;32mPASS[0m SOLID-ISP (node): no fat interfaces
[0;32mPASS[0m SOLID-ISP (python): no fat interfaces
[0;32mPASS[0m SOLID-DIP (java): no domain→infrastructure imports
[0;32mPASS[0m SOLID-DIP (go): no domain→infrastructure imports
[0;32mPASS[0m SOLID-DIP (node): no domain→infrastructure imports
[0;32mPASS[0m SOLID-DIP (python): no domain→infrastructure imports
[0;32mPASS[0m SOLID-DIP (rust): no domain→infrastructure imports

--- Component-per-file ---
[0;32mPASS[0m Component-per-file: no violations

--- Property tests ---
Property tests: skipped (project tier is mvp — production+ required)

--- Comments ---
[1;33mWARN[0m Comments: commented-out code (./scripts/check-code-principles.selftest.sh:11)
[1;33mWARN[0m Comments: commented-out code (./scripts/check-code-principles.selftest.sh:641)
[1;33mWARN[0m Comments: section-divider comment (./scripts/check-code-principles.selftest.sh:639)
[1;33mWARN[0m Comments: comment restates the following line (./scripts/tests/gate-telemetry.selftest.sh:127)
[1;33mWARN[0m Comments: commented-out code (./scripts/antigravity-pretool-guard.sh:8)
[1;33mWARN[0m Comments: commented-out code (./scripts/check-bats-assertions.sh:21)
[1;33mWARN[0m Comments: TODO/FIXME without an issue reference (./scripts/gate-clean-code-lib.sh:97)
[1;33mWARN[0m Comments: commented-out code (./scripts/verify-production-deploy.sh:34)
[1;33mWARN[0m Comments: commented-out code (./scripts/verify-production-deploy.sh:43)
[1;33mWARN[0m Comments: commented-out code (./scripts/check-code-principles.sh:63)
[1;33mWARN[0m Comments: commented-out code (./scripts/check-code-principles.sh:129)
[1;33mWARN[0m Comments: TODO/FIXME without an issue reference (./scripts/check-code-principles.sh:62)
[1;33mWARN[0m Comments: attribution comment (./scripts/check-code-principles.sh:64)
[1;33mWARN[0m Comments: commented-out code (./scripts/pr-size-gate.sh:25)
[1;33mWARN[0m Comments: commented-out code (./scripts/lint-outbox-schema.sh:13)
[1;33mWARN[0m Comments: commented-out code (./scripts/lint-outbox-schema.sh:22)
[1;33mWARN[0m Comments: TODO/FIXME without an issue reference (./scripts/check-saga-timeouts.sh:185)
[1;33mWARN[0m Comments: commented-out code (./scripts/run-mutation.sh:36)
[1;33mWARN[0m Comments: commented-out code (./scripts/run-mutation.sh:40)
[1;33mWARN[0m Comments: section-divider comment (./scripts/ci-smoke-test.sh:51)
[1;33mWARN[0m Comments: section-divider comment (./scripts/ci-smoke-test.sh:53)
[1;33mWARN[0m Comments: section-divider comment (./scripts/ci-smoke-test.sh:90)
[1;33mWARN[0m Comments: section-divider comment (./scripts/ci-smoke-test.sh:92)
[1;33mWARN[0m Comments: section-divider comment (./scripts/ci-smoke-test.sh:132)
[1;33mWARN[0m Comments: section-divider comment (./scripts/ci-smoke-test.sh:134)
[1;33mWARN[0m Comments: section-divider comment (./scripts/ci-smoke-test.sh:149)
[1;33mWARN[0m Comments: section-divider comment (./scripts/ci-smoke-test.sh:151)
[1;33mWARN[0m Comments: commented-out code (./scripts/check-loop-files.sh:10)
[1;33mWARN[0m Comments: section-divider comment (./scripts/init-ci.sh:6)
[1;33mWARN[0m Comments: section-divider comment (./scripts/init-ci.sh:45)
[1;33mWARN[0m Comments: commented-out code (./scripts/run-spec-build.sh:6)
[1;33mWARN[0m Comments: commented-out code (./scripts/run-spec-build.sh:15)
[1;33mWARN[0m Comments: commented-out code (./scripts/check-loop-triage.sh:39)
[1;33mWARN[0m Comments: commented-out code (./scripts/check-loop-triage.sh:49)
[1;33mWARN[0m Comments: commented-out code (./scripts/check-loop-triage.sh:67)
[1;33mWARN[0m Comments: commented-out code (./scripts/token-stats.sh:10)
[1;33mWARN[0m Comments: commented-out code (./scripts/check-agent-loading.sh:13)
[1;33mWARN[0m Comments: commented-out code (./scripts/check-goal-contract.sh:21)
[1;33mWARN[0m Comments: commented-out code (./scripts/agent-test-summary.sh:45)
[1;33mWARN[0m Comments: commented-out code (./scripts/test-run-reuse.sh:41)
[1;33mWARN[0m Comments: commented-out code (./scripts/guard-env.sh:23)
[1;33mWARN[0m Comments: commented-out code (./scripts/check-ci-sweeper.sh:37)
[1;33mWARN[0m Comments: commented-out code (./scripts/detect-risk-profile.sh:18)
[1;33mWARN[0m Comments: commented-out code (./scripts/open-spec-pr.sh:22)
[1;33mWARN[0m Comments: commented-out code (./scripts/check-security-hardening.sh:39)
[1;33mWARN[0m Comments: commented-out code (./scripts/judgment-preflight.sh:16)
[1;33mWARN[0m Comments: commented-out code (./scripts/check-model-env.sh:30)
[1;33mWARN[0m Comments: commented-out code (./scripts/gate-stats.sh:20)
[1;33mWARN[0m Comments: commented-out code (./scripts/check-pr-babysitter.sh:56)
[1;33mWARN[0m Comments: TODO/FIXME without an issue reference (./scripts/check-saga-tests.sh:85)

--- Naming ---
[1;33mWARN[0m Naming: boolean flag parameter (hasDedupStore) (./ci/templates/archunit/OutboxArchRules.java:197)
[1;33mWARN[0m Naming: boolean flag parameter (hasCompensation) (./ci/templates/archunit/SagaArchRules.java:147)
[1;33mWARN[0m Naming: boolean flag parameter (hasStateStore) (./ci/templates/archunit/SagaArchRules.java:201)
[1;33mWARN[0m Naming: more than three parameters (synthesise_silent) (./scripts/voice/tts-worker.py:66)
[1;33mWARN[0m Naming: more than three parameters (run_engine) (./scripts/voice/tts-worker.py:87)
[1;33mWARN[0m Naming: more than three parameters (synthesise_silent) (./scripts/voice/tts-worker.py:90)
[1;33mWARN[0m Naming: more than three parameters (run_engine) (./scripts/voice/tts-worker.py:120)
[1;33mWARN[0m Naming: more than three parameters (handle_line) (./scripts/voice/tts-worker.py:126)
[1;33mWARN[0m Naming: more than three parameters (handle_line) (./scripts/voice/tts-worker.py:154)

--- Null discipline ---
[1;33mWARN[0m Null-discipline: return null (./ci/templates/eslint-saga-rules/saga-compensation.js:65)

---------------------------------------------
[0;31m✘ Design-principles check: 13 FAIL(s), 72 WARN(s).[0m
  Reference: docs/CODING_CONVENTIONS.md §Design Principles, docs/ARCHITECTURE.md, docs/TESTING.md

## Evidence: design-principles gate

command: scripts/check-code-principles.sh
exit: 1
at: 2026-12-24T19:36:00Z

Checking design principles in: . (tier: mvp)

[0;32mPASS[0m Complexity/KISS (java): no violations found
[0;31mFAIL[0m Method body >20 lines (go): ./ci/templates/go-saga-lint.go:45:71:main:KISS_LINES=28
[0;31mFAIL[0m Method body >20 lines (go): ./ci/templates/go-saga-lint.go:101:124:checkCompensationPairs:KISS_LINES=25
[0;31mFAIL[0m Method body >20 lines (node): ./skills/hallmark/site/examples/cobalt-01/script.js:111:242::KISS_LINES=38
[0;32mPASS[0m Complexity/KISS (python): no violations found

--- DRY ---
[1;33mWARN[0m Possible duplication (3x identical 4-line block, first at ./ci/templates/eslint-saga-rules/saga-compensation.js:115): type: "problem", /docs: { /description: /meta: {
[1;33mWARN[0m Possible duplication (3x identical 4-line block, first at ./ci/templates/eslint-saga-rules/saga-compensation.js:132): schema: [], /}, /create(context) { /},
[1;33mWARN[0m Possible duplication (2x identical 4-line block, first at ./ci/templates/eslint-saga-rules/saga-compensation.js:133): }, /create(context) { /return { /schema: [],
[1;33mWARN[0m Possible duplication (2x identical 4-line block, first at ./ci/templates/eslint-saga-rules/saga-compensation.js:135): return { /CallExpression(node) { /if (!isSagaStepCall(node)) return; /create(context) {
[1;33mWARN[0m Possible duplication (2x identical 4-line block, first at ./ci/templates/archunit/OutboxArchRules.java:122): public boolean test(JavaClass javaClass) { /String name = javaClass.getSimpleName(); /return BROKER_SUFFIXES.stream().anyMatch(name::endsWith); /@Override
[1;33mWARN[0m Possible duplication (2x identical 4-line block, first at ./ci/templates/eslint-saga-rules/saga-compensation.js:242): node, /messageId: "directBrokerCall", /data: { name }, /context.report({
[1;33mWARN[0m Possible duplication (2x identical 4-line block, first at ./ci/templates/eslint-saga-rules/saga-compensation.js:243): messageId: "directBrokerCall", /data: { name }, /}); /node,
[1;33mWARN[0m Possible duplication (2x identical 4-line block, first at ./ci/templates/go-saga-lint.go:182): for _, file := range pkg.Files { /for _, decl := range file.Decls { /fn, ok := decl.(*ast.FuncDecl) /violations := 0
[1;33mWARN[0m Possible duplication (2x identical 4-line block, first at ./ci/templates/go-saga-lint.go:105): for _, decl := range file.Decls { /fn, ok := decl.(*ast.FuncDecl) /if !ok { /for _, file := range pkg.Files {
[1;33mWARN[0m Possible duplication (2x identical 4-line block, first at ./ci/templates/go-saga-lint.go:106): fn, ok := decl.(*ast.FuncDecl) /if !ok { /continue /for _, decl := range file.Decls {

--- YAGNI ---
[1;33mWARN[0m Empty method body (java): ./ci/templates/archunit/OutboxArchRules.java:30
[1;33mWARN[0m Empty method body (java): ./ci/templates/archunit/SagaArchRules.java:33
[0;32mPASS[0m YAGNI (go): no premature abstractions detected
[0;32mPASS[0m YAGNI (node): no premature abstractions detected
[0;32mPASS[0m YAGNI (python): no premature abstractions detected

--- SOLID ---
[0;31mFAIL[0m SRP: god file (java) — ./ci/templates/archunit/OutboxArchRules.java: 213 lines, 11 methods (threshold: 150 lines / 15 methods — split by responsibility)
[0;31mFAIL[0m SRP: god file (java) — ./ci/templates/archunit/SagaArchRules.java: 233 lines, 12 methods (threshold: 150 lines / 15 methods — split by responsibility)
[0;31mFAIL[0m SRP: god file (go) — ./ci/templates/go-saga-lint.go: 352 lines, 0 methods (threshold: 150 lines / 15 methods — split by responsibility)
[0;31mFAIL[0m SRP: god file (node) — ./ci/templates/eslint-saga-rules/saga-compensation.js: 292 lines, 8 methods (threshold: 150 lines / 15 methods — split by responsibility)
[0;31mFAIL[0m SRP: god file (node) — ./skills/hallmark/site/examples/cobalt-01/script.js: 242 lines, 9 methods (threshold: 150 lines / 15 methods — split by responsibility)
[0;31mFAIL[0m SRP: god file (python) — ./scripts/voice/tts-worker.py: 191 lines, 15 methods (threshold: 150 lines / 15 methods — split by responsibility)
[0;31mFAIL[0m SRP: stylesheet exceeds max file size (css) — ./skills/hallmark/site/examples/cobalt-01/styles.css: 989 lines (threshold: 200 lines — split stylesheet)
[0;31mFAIL[0m SRP: stylesheet exceeds max file size (css) — ./skills/hallmark/site/css/tokens.css: 1221 lines (threshold: 200 lines — split stylesheet)
[0;31mFAIL[0m SRP: stylesheet exceeds max file size (css) — ./skills/hallmark/site/_tests/05-tracejam-saas/style.css: 457 lines (threshold: 200 lines — split stylesheet)
[0;31mFAIL[0m SRP: stylesheet exceeds max file size (css) — ./skills/hallmark/site/_tests/03-maple-bakery/style.css: 240 lines (threshold: 200 lines — split stylesheet)
[0;32mPASS[0m SOLID-OCP (java): no large type-dispatch chains
[0;32mPASS[0m SOLID-OCP (go): no large type-dispatch chains
[0;32mPASS[0m SOLID-OCP (node): no large type-dispatch chains
[0;32mPASS[0m SOLID-OCP (python): no large type-dispatch chains
[0;32mPASS[0m SOLID-LSP (java): no heavy instanceof dispatch
[0;32mPASS[0m SOLID-LSP (node): no heavy instanceof dispatch
[0;32mPASS[0m SOLID-LSP (python): no heavy isinstance dispatch
[0;32mPASS[0m SOLID-ISP (java): no fat interfaces
[0;32mPASS[0m SOLID-ISP (node): no fat interfaces
[0;32mPASS[0m SOLID-ISP (python): no fat interfaces
[0;32mPASS[0m SOLID-DIP (java): no domain→infrastructure imports
[0;32mPASS[0m SOLID-DIP (go): no domain→infrastructure imports
[0;32mPASS[0m SOLID-DIP (node): no domain→infrastructure imports
[0;32mPASS[0m SOLID-DIP (python): no domain→infrastructure imports
[0;32mPASS[0m SOLID-DIP (rust): no domain→infrastructure imports

--- Component-per-file ---
[0;32mPASS[0m Component-per-file: no violations

--- Property tests ---
Property tests: skipped (project tier is mvp — production+ required)

--- Comments ---
[1;33mWARN[0m Comments: commented-out code (./scripts/check-code-principles.selftest.sh:11)
[1;33mWARN[0m Comments: commented-out code (./scripts/check-code-principles.selftest.sh:641)
[1;33mWARN[0m Comments: section-divider comment (./scripts/check-code-principles.selftest.sh:639)
[1;33mWARN[0m Comments: comment restates the following line (./scripts/tests/gate-telemetry.selftest.sh:127)
[1;33mWARN[0m Comments: commented-out code (./scripts/antigravity-pretool-guard.sh:8)
[1;33mWARN[0m Comments: commented-out code (./scripts/check-bats-assertions.sh:21)
[1;33mWARN[0m Comments: TODO/FIXME without an issue reference (./scripts/gate-clean-code-lib.sh:97)
[1;33mWARN[0m Comments: commented-out code (./scripts/verify-production-deploy.sh:34)
[1;33mWARN[0m Comments: commented-out code (./scripts/verify-production-deploy.sh:43)
[1;33mWARN[0m Comments: commented-out code (./scripts/check-code-principles.sh:63)
[1;33mWARN[0m Comments: commented-out code (./scripts/check-code-principles.sh:129)
[1;33mWARN[0m Comments: TODO/FIXME without an issue reference (./scripts/check-code-principles.sh:62)
[1;33mWARN[0m Comments: attribution comment (./scripts/check-code-principles.sh:64)
[1;33mWARN[0m Comments: commented-out code (./scripts/pr-size-gate.sh:25)
[1;33mWARN[0m Comments: commented-out code (./scripts/lint-outbox-schema.sh:13)
[1;33mWARN[0m Comments: commented-out code (./scripts/lint-outbox-schema.sh:22)
[1;33mWARN[0m Comments: TODO/FIXME without an issue reference (./scripts/check-saga-timeouts.sh:185)
[1;33mWARN[0m Comments: commented-out code (./scripts/run-mutation.sh:36)
[1;33mWARN[0m Comments: commented-out code (./scripts/run-mutation.sh:40)
[1;33mWARN[0m Comments: section-divider comment (./scripts/ci-smoke-test.sh:51)
[1;33mWARN[0m Comments: section-divider comment (./scripts/ci-smoke-test.sh:53)
[1;33mWARN[0m Comments: section-divider comment (./scripts/ci-smoke-test.sh:90)
[1;33mWARN[0m Comments: section-divider comment (./scripts/ci-smoke-test.sh:92)
[1;33mWARN[0m Comments: section-divider comment (./scripts/ci-smoke-test.sh:132)
[1;33mWARN[0m Comments: section-divider comment (./scripts/ci-smoke-test.sh:134)
[1;33mWARN[0m Comments: section-divider comment (./scripts/ci-smoke-test.sh:149)
[1;33mWARN[0m Comments: section-divider comment (./scripts/ci-smoke-test.sh:151)
[1;33mWARN[0m Comments: commented-out code (./scripts/check-loop-files.sh:10)
[1;33mWARN[0m Comments: section-divider comment (./scripts/init-ci.sh:6)
[1;33mWARN[0m Comments: section-divider comment (./scripts/init-ci.sh:45)
[1;33mWARN[0m Comments: commented-out code (./scripts/run-spec-build.sh:6)
[1;33mWARN[0m Comments: commented-out code (./scripts/run-spec-build.sh:15)
[1;33mWARN[0m Comments: commented-out code (./scripts/check-loop-triage.sh:39)
[1;33mWARN[0m Comments: commented-out code (./scripts/check-loop-triage.sh:49)
[1;33mWARN[0m Comments: commented-out code (./scripts/check-loop-triage.sh:67)
[1;33mWARN[0m Comments: commented-out code (./scripts/token-stats.sh:10)
[1;33mWARN[0m Comments: commented-out code (./scripts/check-agent-loading.sh:13)
[1;33mWARN[0m Comments: commented-out code (./scripts/check-goal-contract.sh:21)
[1;33mWARN[0m Comments: commented-out code (./scripts/agent-test-summary.sh:45)
[1;33mWARN[0m Comments: commented-out code (./scripts/test-run-reuse.sh:41)
[1;33mWARN[0m Comments: commented-out code (./scripts/guard-env.sh:23)
[1;33mWARN[0m Comments: commented-out code (./scripts/check-ci-sweeper.sh:37)
[1;33mWARN[0m Comments: commented-out code (./scripts/detect-risk-profile.sh:18)
[1;33mWARN[0m Comments: commented-out code (./scripts/open-spec-pr.sh:22)
[1;33mWARN[0m Comments: commented-out code (./scripts/check-security-hardening.sh:39)
[1;33mWARN[0m Comments: commented-out code (./scripts/judgment-preflight.sh:16)
[1;33mWARN[0m Comments: commented-out code (./scripts/check-model-env.sh:30)
[1;33mWARN[0m Comments: commented-out code (./scripts/gate-stats.sh:20)
[1;33mWARN[0m Comments: commented-out code (./scripts/check-pr-babysitter.sh:56)
[1;33mWARN[0m Comments: TODO/FIXME without an issue reference (./scripts/check-saga-tests.sh:85)

--- Naming ---
[1;33mWARN[0m Naming: boolean flag parameter (hasDedupStore) (./ci/templates/archunit/OutboxArchRules.java:197)
[1;33mWARN[0m Naming: boolean flag parameter (hasCompensation) (./ci/templates/archunit/SagaArchRules.java:147)
[1;33mWARN[0m Naming: boolean flag parameter (hasStateStore) (./ci/templates/archunit/SagaArchRules.java:201)
[1;33mWARN[0m Naming: more than three parameters (synthesise_silent) (./scripts/voice/tts-worker.py:66)
[1;33mWARN[0m Naming: more than three parameters (run_engine) (./scripts/voice/tts-worker.py:87)
[1;33mWARN[0m Naming: more than three parameters (synthesise_silent) (./scripts/voice/tts-worker.py:90)
[1;33mWARN[0m Naming: more than three parameters (run_engine) (./scripts/voice/tts-worker.py:120)
[1;33mWARN[0m Naming: more than three parameters (handle_line) (./scripts/voice/tts-worker.py:126)
[1;33mWARN[0m Naming: more than three parameters (handle_line) (./scripts/voice/tts-worker.py:154)

--- Null discipline ---
[1;33mWARN[0m Null-discipline: return null (./ci/templates/eslint-saga-rules/saga-compensation.js:65)

---------------------------------------------
[0;31m✘ Design-principles check: 13 FAIL(s), 72 WARN(s).[0m
  Reference: docs/CODING_CONVENTIONS.md §Design Principles, docs/ARCHITECTURE.md, docs/TESTING.md

## Evidence: scenario-to-behavior spot check

command: bats scripts/tests/ac-056-spec-pr-completeness.bats
exit: 0
at: 2026-12-24T19:36:01Z

1..13
ok 1 AC-056-01 resume with 5c and 5d missing runs deploy then 5d only
ok 2 AC-056-02 resume with only 5d missing runs only 5d
ok 3 AC-056-03 resume with both done invokes nothing
ok 4 AC-056-04 resume without 30-report.md refuses
ok 5 AC-056-05 resume with non-green 30-report.md refuses
ok 6 AC-056-06 resume with escalated deploy refuses and skips 5d
ok 7 AC-056-07 --report warns with resume command and exits 0
ok 8 AC-056-08 default mode still fails
ok 9 AC-056-09 self-ci wires report on draft and keeps strict step condition
ok 10 AC-056-10 stop after 5b ends stderr with resume command
ok 11 AC-056-11 stop before 5b has no resume command
ok 12 AC-056-12 AGENTS.md carries the operator rule
ok 13 AC-056-13 pr-opener.md carries the operator rule

Finding: no unaccounted behavior — every changed hunk maps to a task in 10-tasks.md.

## Quality gates

# 056 — Report

## Complexity summary
No new functions above CC 6: `resume_report_green` and `resume_spec` are linear guard chains.

## Gate results
- tests: PASS — `bats scripts/tests` no failures (13 new AC-056 tests in scripts/tests/ac-056-spec-pr-completeness.bats)
- orchestration (scripts/check-orchestration.sh): exit 0
- doc-section-refs (scripts/check-doc-section-refs.sh): exit 0
- secrets (scripts/check-no-hardcoded-secrets.sh): exit 0
- agent-line-cap: exit 0
- principles-budget --strict: only pre-existing OVER files under skills/hallmark; none touched.

## Remediation
none

## Files
scripts/run-spec-build.sh, scripts/check-specs-archived.sh, .github/workflows/self-ci.yml, AGENTS.md, docs/spec-pipeline/pr-opener.md

## Final test status (re-verified, evidence in 25-verification.md)
- `bats scripts/tests`: exit 1 — only `AC-049-13` and `AC-049-14` fail; both fail identically on the base tree (verified via git stash), so pre-existing and unrelated to 056. All 13 AC-056 tests pass.
- `scripts/check-code-principles.sh`: exit 1 — every FAIL is in files this spec did not touch (ci/templates/*, skills/hallmark/*, scripts/voice/tts-worker.py); exits 1 on the base tree too. No finding names run-spec-build.sh or check-specs-archived.sh.
- `scripts/check-audit-trail.sh 056-spec-pr-completeness`: exit 0.

## Mutation testing

command: /home/dbueno/projects/std-056/scripts/run-mutation.sh --tier mvp --risk standard --evidence specs/056-spec-pr-completeness/30-report.md
exit: 0
at: 2026-12-24T19:44:38Z
score_covered: n/a
score_including_no_coverage: n/a
threshold: 80
verdict: SKIP
reason: skipped (tier: mvp)

Autopilot: true
Autopilot decisions: 5

## 32-final-audit.md

## Incomplete
- None.

## Assumed without checking
- Real `gh`/GitHub draft-PR behavior of the new self-ci step (only its YAML condition is asserted).

## Not exercised
- `--resume` against real verify-production-deploy.sh / open-spec-pr.sh (stubbed per decision 3).

## 40-deploy.md

# Deploy evidence

Deploy URL: none
Build status: skip
Health check: skip
E2E: skip
Verdict: SKIPPED
Reason: Non-frontend repo — deploy verification not applicable
Checked at: 2026-12-24T19:51:44Z

## 45-decisions.md

Condition: Acceptance criteria ambiguous: CLI shape of check-specs-archived.sh report mode not named
Options: --report flag; env var; separate script
Chosen: Add a --report flag; no-arg default stays strict
Why: Smallest reversible change; default behavior unchanged for ready PRs and main
Reversibility: Reversible: flag can be renamed in a follow-up PR
At: 2026-12-24T19:09:11Z

Condition: Acceptance criteria ambiguous: definition of a green 30-report.md for --resume
Options: Reuse open-spec-pr.sh precondition; new definition
Chosen: Same rule open-spec-pr.sh enforces: file exists, non-empty, no FAIL/BLOCK verdict, has ## Mutation testing block without FAIL/BLOCK
Why: Most conservative; one definition of green across the pipeline
Reversibility: Reversible via PR review
At: 2026-12-24T19:09:11Z

Condition: Acceptance criteria ambiguous: whether --resume must itself verify an open PR exists
Options: Query gh in resume; leave to open-spec-pr.sh
Chosen: Resume does not query gh; it only checks local artifacts; stage 5d push precondition stays in open-spec-pr.sh
Why: Informal acceptance tests stub only SPEC_DEPLOY_CMD/SPEC_PR_CMD; avoids new network dependency
Reversibility: Reversible: a gh check can be added later
At: 2026-12-24T19:09:11Z

Condition: Acceptance criteria ambiguous: resume when 40-deploy.md records Verdict: ESCALATED (phase-3 exhaustion)
Options: Run 5d anyway; skip 5d and stop; refuse
Chosen: Refuse with exit 1 and do not run 5d
Why: Most conservative: spec 031 hands escalated deploys to the human; resume must not archive them
Reversibility: Reversible via follow-up spec
At: 2026-12-24T19:09:11Z

Condition: Acceptance criteria ambiguous: which stops count as after stage 5b for the resume-command stderr line
Options: Only phase 2/3/5d stops; any stop once 5b succeeded
Chosen: Any stop occurring after open-spec-pr.sh --stage 5b returned success, including resume-mode stops
Why: Literal reading of 'any reason'
Reversibility: Reversible via PR review
At: 2026-12-24T19:09:11Z


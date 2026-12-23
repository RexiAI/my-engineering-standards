# 053-mutation-runner-stryker-since

> Spec pipeline archive. Original source: `specs/053-mutation-runner-stryker-since/` (deleted by this script).
> Archived: 2026-12-23

## Original ask

scripts/run-mutation.sh diff mode passes `--since <base>` to Stryker, but Stryker 10.x (verified 10.1.1 in the rexiAI child repo) has no `--since` option: it fails with "error: unknown option '--since'" and run-mutation reports "stryker exited 1 (tooling failure, not a score)". That blocks stage 5a for every JS/TS child repo, so no spec there can reach the draft PR.

Fix diff mode so it scopes mutation to the changed files without `--since`: build the mutate list from the already-computed CHANGED files, intersected with the project's stryker `mutate` globs (never mutate test files), pass it via `--mutate`, keep the incremental cache, the wall-clock budget, the two-pass rule and the scoped-score label from ADR 0028 / docs/TESTING.md §Bounded, scoped mutation runs. If no changed file is instrumentable, skip with exit 2 and SKIP evidence as today. Update docs and the script header that mention `--since`. Add bats coverage with a stub stryker that rejects unknown options.

Found while building rexiAI spec 027. Related harness defects seen in the same run (record as follow-ups, not in this spec's scope unless trivial): run-spec-build.sh default tests gate is `bats scripts/tests` (wrong for JS child repos), fix rounds don't pass SPEC_FIX_EVIDENCE into the spec-builder prompt, and the principles gate runs whole-tree instead of -BaseRef.

## Tasks

# 053 — run-mutation.sh diff mode without Stryker `--since`

Source: `00-informal.md`. Stryker 10.x (10.1.1 observed) rejects `--since`
("error: unknown option '--since'"); diff mode in `scripts/run-mutation.sh`
(line ~216, `STRYKER_ARGS=(--since "$BASE")`) therefore exits 3 on every JS/TS
child repo and blocks stage 5a.

Design: skipped (no UI surface)

Goal contract: none (`12-goal.md` omitted — fix is behavioural, verified by bats
scenarios; SDD path).

## Task 053-1 — Diff mode builds an explicit `--mutate` list

Acceptance file: `20-acceptance/AC-053-diff-mode-mutate-list.md` (AC-053-01..08)

Acceptance criteria:
- Diff mode (no `--all`, no `--only`) never passes `--since` to `stryker run`;
  `grep -n -- '--since' scripts/run-mutation.sh` finds no argument-building line.
- Diff mode builds the mutate list from the already-computed `CHANGED`
  (`git diff --name-only --diff-filter=ACMR "$BASE"`), keeping only files that
  match at least one of the project's stryker `mutate` globs.
- Files matching a test-file pattern (see Open question 2) are excluded even
  when a `mutate` glob matches them.
- The kept files are passed as a single comma-joined `--mutate <list>` argument,
  in `CHANGED` order, no duplicates.
- `--incremental --incrementalFile "$INCREMENTAL"` is still passed on every run.
- The wall-clock `timeout`/`gtimeout` wrapper and exit 124 on expiry are unchanged.
- When `CHANGED` is empty, OR non-empty but no file survives the filter, the
  script prints a skip line, writes SKIP evidence via `write_evidence 2 … "SKIP"`
  and exits 2; `stryker` is not invoked.
- `--only` and `--all` modes keep their current argument shape (`--only` →
  `--mutate <files>`; `--all` → no `--mutate`).
- The evidence block still labels the score as the scoped (diff) surface per
  ADR 0028 / `docs/TESTING.md §Bounded, scoped mutation runs`.
- If the stryker config's `mutate` globs cannot be read (Open question 1), the
  script exits 3 with a message naming the config file; it never falls back to
  mutating unfiltered `CHANGED`.
- `scripts/tests/run-mutation.bats` (or a new `scripts/tests/ac-053-*.bats`)
  uses a stub `npx`/`stryker` that exits non-zero with
  `error: unknown option '<opt>'` for any option outside
  `run --mutate --incremental --incrementalFile`, and contains one test per
  scenario AC-053-01..08 with the ID in the test name.

## Task 053-2 — Remove `--since` from docs and header

Acceptance file: `20-acceptance/AC-053-docs-no-since.md` (AC-053-09..11)

Acceptance criteria:
- `scripts/run-mutation.sh` header comment (lines 9-10) describes diff scoping as
  "changed files ∩ stryker `mutate` globs, minus tests, passed as `--mutate`"
  and does not mention `--since`.
- `docs/TESTING.md` (~line 322), `docs/spec-pipeline/mutation-runner.md`
  (~line 37) no longer state that the script passes `--since`; each names the
  `--mutate` list.
- ADR 0028 change is an appended amendment note (dated, citing spec 053 and
  Stryker 10.x lacking `--since`), not a rewrite of the original decision text.
- After the change, `grep -rn -- '--since' scripts/run-mutation.sh docs/TESTING.md
  docs/spec-pipeline/mutation-runner.md` returns no match. ADR 0028's original
  decision text may keep its `--since` mention; the amendment states it is
  superseded by the `--mutate` list.

## Open questions (human answer before `/build`)

1. **How are `mutate` globs loaded?** Stryker configs may be `.mjs/.cjs/.js/.json`
   (script already detects `$CONFIG`). Proposed default: evaluate the config with
   `node` (dynamic `import()` for `.mjs/.js`, `require` for `.cjs`, `JSON.parse`
   for `.json`), read `mutate`, match with `node:path` `matchesGlob` (Node ≥22)
   or a minimal in-script glob → regex; if `mutate` is absent use Stryker's
   documented default (`{src,lib}/**/!(*.+(s|S)pec|*.+(t|T)est).+(cjs|mjs|js|ts|mts|cts|jsx|tsx|html|vue|svelte)`);
   on load failure exit 3 (AC-053-08). Negated (`!`) globs exclude.
2. **What counts as a test file?** Proposed default: path matches
   `*.spec.*`, `*.test.*`, `*.e2e.*`, or contains a `__tests__/`, `test/`,
   `tests/`, or `e2e/` segment — excluded regardless of `mutate` globs.

## Out of scope — follow-up specs

- `scripts/run-spec-build.sh` default tests gate is `bats scripts/tests`; wrong for
  JS/TS child repos (should derive from project type / `npm test`).
- Fix rounds do not pass `SPEC_FIX_EVIDENCE` into the spec-builder prompt.
- Principles gate runs whole-tree instead of with `-BaseRef` (diff-scoped).

## Resolved decisions (human, 2026-12-21)

1. Mutate-glob loading: accepted default. Load the stryker config via `node` (`.mjs`/`.js`/`.cjs`/`.json`), read `mutate` (`!` globs exclude). Missing `mutate` falls back to Stryker's documented default, verified in `@stryker-mutator/core/schema/stryker-schema.json` (v10.1.1):
   `{src,lib}/**/!(*.+(s|S)pec|*.+(t|T)est).+(cjs|mjs|js|ts|mts|cts|jsx|tsx|html|vue|svelte)` and `!{src,lib}/**/__tests__/**/*.+(cjs|mjs|js|ts|mts|cts|jsx|tsx|html|vue|svelte)`. Unloadable config exits 3.
2. Test-file exclusion: accepted default. `*.spec.*`, `*.test.*`, `*.e2e.*` and anything under `__tests__/`, `test/`, `tests/`, `e2e/` are never mutated, even when a `mutate` glob matches.

## Acceptance scenarios

## AC-053-01 — Changed source files become the --mutate list
## AC-053-02 — Changed files outside mutate globs are dropped
## AC-053-03 — Test files are never mutated
## AC-053-04 — No instrumentable changed file skips with exit 2
## AC-053-05 — No changed files still skips with exit 2
## AC-053-06 — Incremental cache is still used
## AC-053-07 — Budget still enforced
## AC-053-08 — Unreadable mutate config is a tooling failure
## AC-053-09 — Script header describes the --mutate list
## AC-053-10 — TESTING.md and mutation-runner.md drop --since
## AC-053-11 — ADR 0028 amended, not rewritten

## Verification

# 053 verification

Verdict: PASS

## Evidence: scenario traceability
command: scripts/check-scenario-traceability.sh
exit: 0
at: 2026-12-21T21:22:59Z

```
Scenario IDs found: 11 live, 791 archived

PASS AC-053-01 — traced to a test
PASS AC-053-02 — traced to a test
PASS AC-053-03 — traced to a test
PASS AC-053-04 — traced to a test
PASS AC-053-05 — traced to a test
PASS AC-053-06 — traced to a test
PASS AC-053-07 — traced to a test
PASS AC-053-08 — traced to a test
PASS AC-053-09 — traced to a test
PASS AC-053-10 — traced to a test
PASS AC-053-11 — traced to a test


✔ Scenario traceability check: every scenario traced, every reference resolves.
```

## Evidence: full test suite
command: bats scripts/tests
exit: 0
at: 2026-12-21T21:30:49Z

```
ok 1483 AC-044-16-01: required sections exist
ok 1484 AC-044-16-02: the document does not overclaim duplex
ok 1485 AC-044-16-03: privacy and fallback are stated
ok 1486 AC-044-16-04: licensing and weights are stated
ok 1487 AC-044-16-05: never-list and exit codes match the code
ok 1488 AC-044-16-06: configuration matches print-config
ok 1489 AC-044-16-07: the ADR is recorded
ok 1490 AC-044-16-08: repo gates stay green and no weights are tracked
```

## Evidence: complexity gate
command: bash scripts/check-code-principles.sh -BaseRef main
exit: 0
at: 2026-12-21T21:30:50Z

```
PASS SOLID-LSP (node): no heavy instanceof dispatch
PASS SOLID-LSP (python): no heavy isinstance dispatch
PASS SOLID-ISP (java): no fat interfaces
PASS SOLID-ISP (node): no fat interfaces
PASS SOLID-ISP (python): no fat interfaces
PASS SOLID-DIP (java): no domain→infrastructure imports
PASS SOLID-DIP (go): no domain→infrastructure imports
PASS SOLID-DIP (node): no domain→infrastructure imports
PASS SOLID-DIP (python): no domain→infrastructure imports
PASS SOLID-DIP (rust): no domain→infrastructure imports

--- Component-per-file ---
PASS Component-per-file: no violations

--- Property tests ---
Property tests: skipped (project tier is mvp — production+ required)

--- Comments ---

--- Naming ---

--- Null discipline ---

---------------------------------------------
✔ Design-principles check: 0 FAIL(s), 0 WARN(s).
```

## Evidence: design-principles gate
command: bash scripts/check-code-principles.sh -BaseRef main | grep -cE 'FAIL'
exit: 0
at: 2026-12-21T21:30:52Z

```
1
```

## Evidence: scenario-to-behavior spot check
command: bats scripts/tests/ac-053-mutation-mutate-list.bats
exit: 0
at: 2026-12-21T21:30:55Z

```
1..14
ok 1 AC-053-01 — changed source files become the --mutate list
ok 2 AC-053-02 — changed files outside mutate globs are dropped
ok 3 AC-053-03 — test files are never mutated
ok 4 AC-053-04 — no instrumentable changed file skips with exit 2
ok 5 AC-053-05 — no changed files still skips with exit 2
ok 6 AC-053-06 — incremental cache is still used
ok 7 AC-053-07 — budget still enforced
ok 8 AC-053-08 — unreadable mutate config is a tooling failure
ok 9 unit — missing mutate falls back to Stryker's default globs
ok 10 unit — negated globs exclude and json/cjs configs load
ok 11 unit — --only keeps its --mutate shape and --all passes no --mutate
ok 12 AC-053-09 — script header describes the --mutate list, no --since
ok 13 AC-053-10 — TESTING.md and mutation-runner.md drop --since
ok 14 AC-053-11 — ADR 0028 amended, not rewritten
```

Finding: no unaccounted behavior — diff limited to run-mutation.sh diff-mode mutate list, docs, ADR 0028 amendment, bats test.

## Quality gates

# 053 report

## Tasks
- 053-1: `scripts/run-mutation.sh` diff mode builds `--mutate` from CHANGED ∩ stryker `mutate` globs (config evaluated via node; Stryker default globs when absent), minus test files; empty → SKIP exit 2; unreadable config → exit 3.
- 053-2: header, `docs/TESTING.md`, `docs/spec-pipeline/mutation-runner.md` drop `--since`; ADR 0028 amendment appended.

## Gate results
- full bats suite (`bats scripts/tests`, 1490 tests): no `not ok`.
- `ac-053-mutation-mutate-list.bats`: 14/14 ok (AC-053-01..11 + 3 unit).
- traceability (`scripts/check-scenario-traceability.sh`): PASS, all AC-053 traced.
- secrets (`scripts/check-no-hardcoded-secrets.sh`): PASS.
- complexity-and-principles (`scripts/check-code-principles.sh -BaseRef main`): 0 FAIL, 0 WARN (see 25-verification.md).
- `check-audit-trail.sh 053-mutation-runner-stryker-since`: exit 0. Mutation gate not run.

## Complexity
Added `filter_changed` helper functions each ≤6 branches.

## Remediation
none

## Mutation testing

command: /home/dbueno/projects/my-engineering-standards-spec-053/scripts/run-mutation.sh --tier mvp --risk standard --evidence specs/053-mutation-runner-stryker-since/30-report.md
exit: 0
at: 2026-12-23T10:34:52Z
score_covered: n/a
score_including_no_coverage: n/a
threshold: 80
verdict: SKIP
reason: skipped (tier: mvp)

## 32-final-audit.md

## Incomplete
- None for tasks 053-1 and 053-2.

## Assumed without checking
- Real Stryker 10.x behaviour with a comma-joined `--mutate` list (stub only; `--mutate` is a documented Stryker option).
- `path.matchesGlob` (Node 24 here) is assumed on child repos; Node <22 would hit the exit-3 path.

## Not exercised
- Live Stryker run; `scripts/check-audit-trail.sh`, `scripts/record-gate-run.sh`, mutation gate.

## 40-deploy.md

# Deploy evidence

Deploy URL: none
Build status: skip
Health check: skip
E2E: skip
Verdict: SKIPPED
Reason: Non-frontend repo — deploy verification not applicable
Checked at: 2026-12-23T10:47:50Z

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

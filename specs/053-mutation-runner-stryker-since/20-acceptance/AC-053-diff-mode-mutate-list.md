# AC-053: Diff mode scopes Stryker with an explicit `--mutate` list

Common Given for all scenarios: a git repo with a stryker config whose `mutate`
globs are `["src/**/*.ts"]`, base ref `B`, and a stub `npx stryker` on `PATH`
that records its argv and exits 1 with `error: unknown option '<opt>'` for any
option other than `run`, `--mutate`, `--incremental`, `--incrementalFile`;
otherwise it writes a valid report at `reports/mutation/mutation.json`.

## AC-053-01 — Changed source files become the --mutate list
Given `src/a.ts` and `src/b.ts` are changed against `B`
When `scripts/run-mutation.sh --base B --tier production` runs
Then the stub receives `--mutate src/a.ts,src/b.ts`
And the stub does not receive `--since`
And the script exits with the score-based code (0 or 1), not 3

## AC-053-02 — Changed files outside mutate globs are dropped
Given `src/a.ts`, `README.md` and `scripts/x.sh` are changed against `B`
When diff mode runs
Then the stub receives `--mutate src/a.ts`

## AC-053-03 — Test files are never mutated
Given `src/a.ts` and `src/a.spec.ts` are changed against `B`
And the `mutate` globs are `["src/**/*.ts"]` (which match both)
When diff mode runs
Then the stub receives `--mutate src/a.ts`

## AC-053-04 — No instrumentable changed file skips with exit 2
Given only `README.md` and `src/a.test.ts` are changed against `B`
When diff mode runs
Then the stub is not invoked
And the script exits 2
And the `--evidence` file contains a `## Mutation testing` block with `SKIP`

## AC-053-05 — No changed files still skips with exit 2
Given no files are changed against `B`
When diff mode runs
Then the stub is not invoked
And the script exits 2 with SKIP evidence

## AC-053-06 — Incremental cache is still used
Given `src/a.ts` is changed against `B`
When diff mode runs with `--incremental-file cache.json`
Then the stub receives `--incremental --incrementalFile cache.json`

## AC-053-07 — Budget still enforced
Given `src/a.ts` is changed against `B`
And the stub sleeps longer than the budget
When diff mode runs with `--budget 1`
Then the script exits 124

## AC-053-08 — Unreadable mutate config is a tooling failure
Given `src/a.ts` is changed against `B`
And the stryker config file cannot be evaluated
When diff mode runs
Then the stub is not invoked
And the script exits 3 with a message naming the config file

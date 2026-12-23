# AC-053: Docs and script header no longer describe `--since`

## AC-053-09 — Script header describes the --mutate list
Given `scripts/run-mutation.sh` after the change
When its leading comment block is read
Then the scope bullet describes changed files ∩ `mutate` globs minus tests, passed via `--mutate`
And the comment block contains no `--since`

## AC-053-10 — TESTING.md and mutation-runner.md drop --since
Given `docs/TESTING.md` and `docs/spec-pipeline/mutation-runner.md`
When `grep -n -- '--since'` runs on both
Then it returns no match
And each describes diff mode as passing a `--mutate` list

## AC-053-11 — ADR 0028 amended, not rewritten
Given `docs/adr/0028-bounded-mutation-runs.md`
When it is read
Then it ends with an amendment note citing spec 053 and Stryker 10.x having no `--since`
And the note states the `--since` scoping is superseded by a `--mutate` list of changed files ∩ `mutate` globs minus tests
And the original decision text above the note is unchanged

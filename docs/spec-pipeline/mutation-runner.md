# Mutation evidence (stage 5a)

Index: `docs/SPEC_PIPELINE.md` — read §Stages and §Remediation budget.
Must read: `docs/spec-pipeline/audit-contract.md` (§Audit contract) for the
`30-report.md` evidence-block format.

Deliverable: the `## Mutation testing` block in `specs/NNN-slug/30-report.md`,
written by `scripts/run-mutation.sh --evidence <path>`. No mutation agent
exists; the script is the producer and the only writer of that block.

## Why a script, not an agent

Mutation testing produces a number, not a judgement. The bounded wrapper already
exists (ADR 0028): it scopes the run, caches the incremental result, enforces a
wall-clock budget, and reads the score from Stryker's JSON report. An agent
between the tool and the number is exactly where a fabricated green comes from;
the script fails closed and its exit code is the verdict.

## Invocation

```bash
scripts/run-mutation.sh --tier <mvp|production|multi-service|unknown> \
  [--risk standard|high] --evidence specs/NNN-slug/30-report.md
```

- `--tier mvp` with `--risk standard` writes `skipped (tier: mvp)` and exits 0
  without invoking the tool.
- `production`, `multi-service`, and `unknown` run; an unknown tier is never a
  skip. `--risk high` runs even on `mvp`. `--risk` defaults to `standard`.

The existing flags are unchanged: `--base`, `--budget`, `--threshold`,
`--report`, `--incremental-file`, `--only`, `--all`. The default threshold stays
`80` and the default budget stays `900` seconds.

## Bounded runs (ADR 0028)

- **Scope**: the change surface, only. `--base <ref>` passes Stryker a `--mutate`
  list of the changed files that match the project's `mutate` globs, minus test
  files; with none left the run skips (exit 2).
- **Cache**: `--incremental` with a stable incremental file, so a re-run tests
  only mutants whose source or killing tests changed.
- **Budget**: a wall-clock cap (default 900 s, `MUTATION_BUDGET_SECONDS`). On
  expiry the partial report is kept and the exit code is 124 — the run records a
  scoped score and stops; it never hangs.
- **Two passes, then stop**: one scope pass, at most one targeted survivor pass
  (`--only <survivor files>`). Two runs are the whole budget for one spec; there
  is no loop that retries until the score passes.
- **Whole tree** (`--all`) is pre-release, never stage 5a.

The score carries both denominators — covered code and the set including
`NoCoverage` — never one as the other. A score still below threshold after the
survivor pass is recorded and stops; do not spin.

## Evidence block

`--evidence PATH` appends exactly one block:

```
## Mutation testing

command: scripts/run-mutation.sh --tier production --evidence specs/NNN-slug/30-report.md
exit: 1
at: 2026-08-15T10:00:00Z
score_covered: 62.5
score_including_no_coverage: 41.2
threshold: 80
verdict: FAIL
```

`verdict:` is `PASS`, `FAIL`, or `SKIP`; `exit:` is the script's own exit code,
which the block never changes. The builder writes the rest of `30-report.md` and
never the `## Mutation testing` section.

## Full suite, one final time

Mutation testing itself always runs — no path skips, reuses, or truncates the mutation run. After the mutation-kill work, run
`scripts/test-run-reuse.sh --check specs/NNN-slug/25-verification.md`.

- **`REUSE <hash>` (exit 0)** — Execute no test command. The `30-report.md` row
  carries the Verifier's `command:`, `exit: 0`, and `at:` verbatim, plus
  `reused-from: 25-verification.md §Evidence: full test suite (test-run hash <hash>)`.
- **`RERUN <reason>` (exit 1)** — run the suite through
  `scripts/agent-test-summary.sh --run <log-path> -- <real command>` and record
  your own `command:` / `exit:` / `at:` plus the post-run `Test-run hash:`. If a
  pre-run hash differs, add `tree-changed-during-run` naming both hashes.
  No `reused-from:` line is written in this branch.

Reuse is granted only on an exact hash match against the current worktree, so a
stale, absent, or unreadable record can only cost a re-run. The fingerprint
excludes `25-verification.md` and `runs.jsonl`.

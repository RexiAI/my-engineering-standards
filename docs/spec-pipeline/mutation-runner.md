# Mutation evidence (stage 5a)

Index: `docs/SPEC_PIPELINE.md` — read §Stages and §Remediation budget.
Must read: `docs/spec-pipeline/audit-contract.md` (§Audit contract) for the
`30-report.md` evidence-block format.

Deliverable: the `## Mutation testing` block in `specs/NNN-slug/30-report.md`,
written by `scripts/run-mutation.sh --evidence <path>`. No mutation agent
exists; the script is the producer and the only writer of that block.

## Why a script, not an agent

Mutation testing produces a number, not a judgement. The bounded wrapper already
exists (ADR 0028): it scopes the run to the change surface, caches the
incremental result, enforces a wall-clock budget, and reads the score from
Stryker's JSON report. Wrapping that in an agent added a language model between
the tool and the number, which is exactly where a fabricated green would come
from. The script fails closed and its exit code is the verdict.

## Invocation

```bash
scripts/run-mutation.sh --tier <mvp|production|multi-service|unknown> \
  [--risk standard|high] --evidence specs/NNN-slug/30-report.md
```

- `--tier mvp` with `--risk standard` writes `skipped (tier: mvp)` and exits 0
  without invoking the mutation tool.
- `production`, `multi-service`, and `unknown` run the scoped pass. An unknown
  tier is treated as requiring mutation, never as a skip.
- `--risk high` runs the scoped pass even on `mvp`: a high-risk diff is never
  skipped on a low tier.
- `--risk` defaults to `standard`.

The existing flags are unchanged: `--base`, `--budget`, `--threshold`,
`--report`, `--incremental-file`, `--only`, `--all`. The default threshold stays
`80` and the default budget stays `900` seconds.

## Bounded runs (ADR 0028)

- **Scope**: the change surface, only. `--base <ref>` passes `--since <ref>` to
  Stryker, so the project's `mutate` globs and the diff intersect.
- **Cache**: `--incremental` with a stable incremental file, so a re-run tests
  only mutants whose source or killing tests changed.
- **Budget**: a wall-clock cap (default 900 s, `MUTATION_BUDGET_SECONDS`). On
  expiry the partial report is kept and the exit code is 124 — the run records a
  scoped score and stops; it never hangs.
- **Two passes, then stop**: one scope pass, at most one targeted survivor pass
  (`--only <survivor files>`). Two runs are the whole budget for one spec; there
  is no loop that retries until the score passes.
- **Read before re-running**: an existing `reports/mutation/mutation.json` is
  evidence. If the change surface has not moved, consume it; do not start
  another scope pass.
- **Whole tree** (`--all`) is pre-release, never stage 5a.

The score is labelled with both denominators — covered code and the same set
including `NoCoverage` — and never presented as the other. If the score is still
below the threshold after the survivor pass, record it and stop; do not spin.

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

The Verifier already ran the full suite; mutation-killing tests are new code it
never saw, so the suite must be shown green again — not necessarily executed
again. The decision is mechanical:

1. **Mutation testing itself always runs** when the tier/risk rule says so.
   Nothing in this section shortens or reuses it.
2. After the mutation-kill work, run
   `scripts/test-run-reuse.sh --check specs/NNN-slug/25-verification.md`.
3. **Exit 0 (`REUSE <hash>`) → reuse the Verifier's run.** Execute no test command.
   The suite already ran, on this exact tree. The `30-report.md` final-test-status
   row carries the Verifier's `command:`, `exit: 0`, and `at:` values
   **verbatim** — the run did happen, then — plus one extra line:
   `reused-from: 25-verification.md §Evidence: full test suite (test-run hash <hash>)`.
4. **Exit 1 (`RERUN <reason>`) → run the suite yourself**, through
   `scripts/agent-test-summary.sh --run <log-path> -- <real command>`. Record your
   own `command:` / `exit:` / `at:` plus the post-run `Test-run hash:` from
   `scripts/test-run-reuse.sh --print-hash`. If a pre-run hash differs, add the
   finding line `tree-changed-during-run` naming both hashes and record the
   post-run one.
5. **The fail-safe direction is a redundant run, never a skipped one.** Reuse is
   granted only on an exact hash match against the current worktree, so a stale,
   absent, or unreadable record can only cost a re-run. The fingerprint excludes
   `25-verification.md` and `runs.jsonl`.

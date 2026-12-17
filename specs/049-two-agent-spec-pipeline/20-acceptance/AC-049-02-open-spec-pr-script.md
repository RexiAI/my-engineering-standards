# AC-049-02: Deterministic PR & archive script (`scripts/open-spec-pr.sh`)

## AC-049-05 — Stage 5b dry-run validates preconditions and plans commits, push, and draft PR
Given a temporary git repository on branch `spec/049-sample`
And `specs/049-sample/10-tasks.md` with two numbered tasks
And `specs/049-sample/30-report.md` with all configured gates green including a green `## Mutation testing` block
And a passing `scripts/check-audit-trail.sh` check
When `scripts/open-spec-pr.sh --stage 5b --dry-run 049-sample` is executed
Then the script exits 0
And stdout describes per-task conventional commits, pushing `spec/049-sample`, and opening a draft PR (`--draft`) linking `10-tasks.md` and `30-report.md`
And git history and remote refs are unchanged.

## AC-049-06 — Stage 5d archives the spec and commits archive plus `runs.jsonl`
Given a temporary git repository on branch `spec/049-sample` with a green `30-report.md` and `40-deploy.md`
When `scripts/open-spec-pr.sh --stage 5d --dry-run 049-sample` (or with a stubbed remote) is executed
Then the script exits 0
And it invokes `scripts/archive-spec.sh 049-sample`
And it stages the archive output and `runs.jsonl` in the docs/archive commit (never in a task commit) and pushes `spec/049-sample`.

## AC-049-07 — Repush mode pushes a Phase 2 CI fix without creating a duplicate PR
Given a temporary git repository on branch `spec/049-sample` with a green `30-report.md` and a Phase 2 fix commit
When `scripts/open-spec-pr.sh --stage repush --dry-run 049-sample` is executed
Then the script exits 0
And it plans a normal push to `spec/049-sample`
And it does not invoke `gh pr create`.

## AC-049-08 — Refuses `main`, `master`, or any non-`spec/NNN-slug` branch
Given a temporary git repository checked out on `main`, `master`, or `feature/other`
When `scripts/open-spec-pr.sh --stage 5b 049-sample` is executed
Then the script exits non-zero
And stderr states the branch precondition violation
And zero commits or pushes are performed.

## AC-049-09 — Refuses missing or non-green `30-report.md` or missing mutation evidence
Given a temporary git repository on branch `spec/049-sample`
When `scripts/open-spec-pr.sh --stage 5b 049-sample` is executed with `30-report.md` missing, or containing a `FAIL`/`BLOCK` gate, or missing a green `## Mutation testing` block
Then the script exits non-zero in every case
And stderr identifies the failing `30-report.md` or mutation precondition
And zero commits or pushes are performed.

## AC-049-10 — Enforces T3 prohibitions against force-push, merge, tag, and branch deletion
Given a temporary git repository on branch `spec/049-sample` with green preconditions
When `scripts/open-spec-pr.sh` is invoked with any T3 flag (`--force`, `-f`, `--force-with-lease`, `--merge`, `--tag`, `--delete-branch`)
Then the script exits non-zero immediately
And stderr states the T3 prohibition
And `scripts/open-spec-pr.sh` contains no `git push --force`, `git push -f`, `git tag`, `gh pr merge`, or `git branch -D` execution path.

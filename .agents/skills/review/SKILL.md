---
name: review
description: Run a read-only code review of a PR, branch/commit range, or current local diff via the pr-review subagent. Trigger with /review.
license: See repo root
---

# Read-Only Code Review (`/review`)

Thin Antigravity slash-command pointer to `commands/review.md` and the read-only `pr-review` subagent (`agents/pr-review.md`).

## When to use

- User invokes `/review <PR number>` (e.g. `/review 123`), `/review <branch-or-commit-range>` (e.g. `/review main..HEAD`), or `/review` with no arguments for the current local diff.

## Procedure

1. Read `commands/review.md` for the canonical invocation contract.
2. Gather the requested diff read-only without mutating the working tree or writing temp files:
   - **PR number**: read PR metadata and diff via `gh pr view` / `gh pr diff`.
   - **Branch or commit range**: read `git diff <range>`.
   - **Omitted arguments**: read the current local diff (`git diff` and `git diff --cached`).
3. Call `invoke_subagent` with:
   - `TypeName`: `"pr-review"`
   - `Role`: `"PR Reviewer"`
   - `Prompt`: Include the gathered diff and context inline, requesting findings with concrete suggested fixes.
4. Wait for the subagent notification and return the review output verbatim.

## Scope boundaries

- Strictly read-only: review findings and concrete suggested fixes only.
- Never edits files, commits, approves, merges, or pushes (enforced by `agents/pr-review.md`).

## Validation

- Structural validation is covered by `scripts/check-antigravity.sh` and `scripts/tests/ac-052-e2e-review-commands.bats`.

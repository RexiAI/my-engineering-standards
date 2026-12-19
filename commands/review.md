---
description: Run a read-only code review of a PR, branch/commit range, or local diff using the pr-review subagent.
---

Review the requested diff read-only using the `pr-review` subagent: $ARGUMENTS

1. Gather the target diff read-only without modifying the working tree or creating temp files:
   - **PR number** (e.g. `123` or `#123`): fetch PR metadata and diff read-only (`gh pr view` / `gh pr diff`).
   - **Branch or commit range** (e.g. `main..HEAD` or `abc123..def456`): capture `git diff <range>`.
   - **Omitted `$ARGUMENTS`**: capture the current local diff (`git diff` and `git diff --cached`).
2. Pass the gathered diff and context inline in the prompt to the `pr-review` subagent.
3. Preserve `pr-review`'s read-only scope lock defined in `agents/pr-review.md`:
   - Review findings with concrete suggested fixes only.
   - Never edit files, commit, approve, merge, or push.
4. Return the subagent's review output verbatim.

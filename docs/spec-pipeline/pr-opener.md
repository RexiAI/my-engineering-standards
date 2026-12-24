# PR & Archive script (`scripts/open-spec-pr.sh` — stages 5b, 5d, and repush)

Index: `docs/SPEC_PIPELINE.md` — read §Stages and §Commit and push carve-out.
Must read: `docs/spec-pipeline/audit-contract.md` (§Audit contract,
§Definition of done).

Owner: `scripts/open-spec-pr.sh` (a deterministic, gate-checked script — not an
LLM agent; ADR 0035). It is the sole holder of the T2 remote-write carve-out.

Deliverable: a draft PR on `spec/NNN-slug` (`--stage 5b`), Phase 2 CI-fix
repushes (`--stage repush`), and the final archive commit (`--stage 5d`).

## Preconditions & T3 enforcement

When `specs/NNN-slug/12-goal.md` exists, the precondition also runs
`scripts/check-goal-contract.sh <NNN-slug>` (contract shape, attempt records,
report `## Goal` evidence, fenced paths, and the base-branch verifier) before
any commit or push. A failing goal-contract gate halts the stage.

Before any git write or push, `scripts/open-spec-pr.sh` enforces:

1. **T3 prohibitions (programmatic rejection)**: `--force`, `-f`,
   `--force-with-lease`, `--merge`, `--tag`, and `--delete-branch` exit non-zero
   immediately. The script contains no force-push, merge, tag, or branch-deletion
   execution path.
2. **Credentials**: `$GITHUB_TOKEN` and `$GH_TOKEN` must be non-empty for live
   (non-`--dry-run`) runs; the script never sources env files — it stops and
   reports when missing.
3. **Branch precondition**: current branch must match `spec/NNN-slug`. `main`,
   `master`, detached HEAD, and any other branch are refused with zero commits or
   pushes.
4. **Report precondition**: `specs/NNN-slug/30-report.md` must exist, be
   non-empty, carry zero `FAIL`/`BLOCK` gate verdicts, and include a green
   `## Mutation testing` block.

## Archive in the PR

`scripts/archive-spec.sh NNN-slug` writes a one-pager to
`docs/changes/NNN-slug.md` (ask, tasks, scenario IDs, verdict,
mutation/complexity, plus the goal contract and `## Goal attempts` summary
when `12-goal.md` exists) and removes `specs/NNN-slug/`.
**Stage 5d runs it as the pipeline's final act, inside the PR, after
stage 5c's deploy verification**, so the merge commit carries the archive.

Enforcement: `scripts/check-specs-archived.sh` (`validate` job of
`.github/workflows/self-ci.yml`) fails a *mergeable* PR or a push to `main` that
would land a *finished* spec (one with a `30-report.md`) without its archive;
`git ls-files`-based, so untracked scratch is ignored. Self CI scopes this gate
to merge readiness: draft PRs and non-main branch pushes skip it, because stage
5b opens the spec PR as a draft and stage 5d archives after deploy verification.
Marking the PR ready (`ready_for_review`) re-runs Validate, so an unarchived
finished spec cannot merge. `archive-spec.sh` refuses a spec with no
`30-report.md`; a human may run it post-merge for legacy specs.

## Stage 5b — commit, push, open the draft PR

`scripts/open-spec-pr.sh --stage 5b [--dry-run] <NNN-slug>`

1. Runs `scripts/check-audit-trail.sh <NNN-slug>`. Non-zero → stop; zero commits
   or pushes.
2. Stages task work (never staging `runs.jsonl` in a task commit) and creates
   conventional commit(s) from `specs/NNN-slug/10-tasks.md`.
3. Pushes `spec/NNN-slug` to `origin`.
4. Opens a **draft** PR (`gh pr create --draft`) whose body links
   `specs/NNN-slug/10-tasks.md` and `specs/NNN-slug/30-report.md`.

## Stage repush — Phase 2 CI fix re-push

`scripts/open-spec-pr.sh --stage repush [--dry-run] <NNN-slug>`

Commits any Phase 2 fix changes (excluding `runs.jsonl`) and pushes
`spec/NNN-slug` without calling `gh pr create`.

## Stage 5d — archive, then push the archive commit

`scripts/open-spec-pr.sh --stage 5d [--dry-run] <NNN-slug>`

1. Runs `scripts/archive-spec.sh <NNN-slug>`.
2. Stages `docs/changes/NNN-slug.md`, the removed `specs/NNN-slug/` paths, and
   `runs.jsonl` together in the docs/archive commit.
3. Commits and pushes `spec/NNN-slug` to `origin`.

## Reporting a PR ready

Operator rule: a spec PR is reported ready only when `docs/changes/<slug>.md` exists on the branch and `gh pr checks <n> --watch` has finished with every check passing; reporting from a partial check list is forbidden. If the driver stops after 5b, run `scripts/run-spec-build.sh --resume <slug>`.

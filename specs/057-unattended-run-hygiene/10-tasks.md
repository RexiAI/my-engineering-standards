# 057 — Unattended run hygiene: tasks

Design: skipped (no UI surface)

Goal contract: omitted (no pre-existing yes/no verifier on the base branch; SDD).

Scenario IDs use the spec number: `AC-057-NN`, unique across all files in
`20-acceptance/`.

## Task 1 — Specifier read-only shell permissions

File: `agents/spec-specifier.md` (frontmatter only).

- `permission.bash` contains `allow` entries for exactly these read-only
  commands: `cat *`, `ls *`, `wc *`, `grep *`, `rg *`, `head *`, `sed -n *`,
  `git log*`, `git diff*`, `git show*`.
- `permission.bash` keeps `"git push*": deny` and a catch-all `"*": ask`.
- No `allow` entry matches `rm`, `git push`, `git commit`, `mv`, `cp`, `tee`,
  or a bare `sed *` (in-place edit possible).
- `permission.edit` stays `"specs/**": allow` and `"*": deny`; no other edit key.
- Body prose unchanged except where needed to stay consistent; file stays
  ≤120 lines (`scripts/check-agent-line-cap.sh` exit 0).
- Acceptance: `AC-057-01`..`AC-057-03` (`20-acceptance/AC-057-specifier-permissions.md`).

## Task 2 — Driver fails stage 1 that leaves no `10-tasks.md`

File: `scripts/run-spec-build.sh`.

- After `invoke_specifier` returns (success or not), when
  `specs/<slug>/10-tasks.md` is absent the driver exits non-zero.
- stderr contains a line naming the stage and the missing path:
  `ERROR: stage 1 (spec-specifier) ended without specs/<slug>/10-tasks.md`.
- The existing check for missing `20-acceptance/` is kept (separate message
  allowed); when both artifacts exist the driver proceeds to stage 2 as before.
- Acceptance: `AC-057-04`..`AC-057-05` (`20-acceptance/AC-057-driver-stage1-check.md`).

## Task 3 — `archive-spec.sh` strips ANSI escapes

File: `scripts/archive-spec.sh`.

- Every file the script writes (the `docs/changes/<slug>.md` archive) passes
  through a filter that removes ANSI CSI sequences (`ESC [ … final-byte`,
  e.g. `ESC[0;32m`, `ESC[0m`) and any remaining lone ESC (0x1B) byte.
- Visible text is kept: input `ESC[0;32mPASSESC[0m` becomes `PASS`.
- Input without ESC bytes is written byte-identical to the current behaviour.
- Acceptance: `AC-057-06`..`AC-057-07` (`20-acceptance/AC-057-archive-strip-ansi.md`).

## Task 4 — ESC-byte check for `docs/changes/` and `specs/`

New file: `scripts/check-no-escape-bytes.sh` (+ bats coverage); wired into
self-ci alongside the other `scripts/check-*.sh` gates.

- Scans files tracked by git (`git ls-files`) under `docs/changes/` and `specs/`.
- Exits 1 when any scanned file contains byte 0x1B, printing each offending
  path; exits 0 otherwise.
- Accepts an optional root directory argument so bats can run it against a
  fixture git repo.
- Untracked files are not scanned.
- Acceptance: `AC-057-08`..`AC-057-10` (`20-acceptance/AC-057-escape-byte-check.md`).

## Task 5 — `/spec … autopilot` delegates stages 2–5d to the driver

File: `commands/spec.md` (autopilot path only).

- Autopilot path instructs handing stages 2–5d to
  `scripts/run-spec-build.sh` and no longer describes running them inline.
- Its final-line instruction states: when `docs/changes/<slug>.md` does not
  exist, the last line printed names `scripts/run-spec-build.sh --resume <slug>`.
- Non-autopilot path unchanged.
- Docs grep: `commands/spec.md` contains `run-spec-build.sh` and `--resume`.
- Acceptance: `AC-057-11`..`AC-057-12` (`20-acceptance/AC-057-spec-autopilot-delegation.md`).

## Cross-cutting

- Existing suites stay green.
- Diff under 400 lines excluding `specs/` files.

## Open questions

None blocking. Autopilot defaults recorded in `45-decisions.md`.

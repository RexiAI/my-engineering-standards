# 057-unattended-run-hygiene

> Spec pipeline archive. Original source: `specs/057-unattended-run-hygiene/` (deleted by this script).
> Archived: 2026-12-25

## Original ask

# 057 — Unattended runs: specifier permissions and clean archive text

Builds on 056 (`run-spec-build.sh --resume`). Three defects seen on 2026-12-24.

## 1. Driver-run specifier cannot write its artifacts
`run-spec-build.sh` runs `opencode run --agent spec-specifier ...`. The agent's frontmatter
has `bash: "*": ask`. In a non-interactive run every shell call is auto-rejected
("This non-interactive run cannot ask the user for permission"), so the agent printed
`10-tasks.md` and the acceptance files to stdout and wrote nothing (spec 055, logs
`std-055.log`, `std-055b.log`). Fix: give the specifier the read-only shell commands it
needs (`cat`, `ls`, `wc`, `grep`, `rg`, `head`, `sed -n`, `git log`, `git diff`, `git show`)
as `allow`, keep everything else `ask`/deny, keep `edit` limited to `specs/**`. The driver
must fail the stage (non-zero, clear message) when stage 1 ends without `10-tasks.md`.

## 2. Archive copies terminal colour codes
`docs/changes/056-spec-pr-completeness.md` was archived with raw ANSI escapes
(`ESC[0;32mPASS ESC[0m`) copied from gate output. The PR review job then failed:
"the diff contains terminal escape sequences". Fix: `archive-spec.sh` strips ANSI
escape sequences from everything it writes, and a check fails when any tracked file
under `docs/changes/` or `specs/` contains an ESC byte.

## 3. `/spec ... autopilot` stops after 5b without saying so
Specs 055 and 056 ran through `/spec <slug> autopilot`, opened the draft PR, and ended
without 5c/5d and without telling the operator. Fix: `commands/spec.md` (autopilot path)
must hand stages 2–5d to `scripts/run-spec-build.sh` instead of doing them inline, and
its final line names `scripts/run-spec-build.sh --resume <slug>` whenever
`docs/changes/<slug>.md` does not exist yet.

## Acceptance
- bats: specifier frontmatter allows the read-only commands, does not allow `git push`,
  `rm`, or writes outside `specs/**`.
- bats: driver stops non-zero with a clear message when stage 1 leaves no `10-tasks.md`.
- bats: `archive-spec.sh` output has no ESC byte when its input has colour codes.
- bats: the new ESC check fails on a fixture with an ESC byte and passes on clean text.
- docs grep: `commands/spec.md` autopilot delegates to `run-spec-build.sh` and mentions `--resume`.
- Existing suites green. Diff under 400 lines excluding spec files.

## Tasks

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

## Acceptance scenarios

## AC-057-01 — Read-only commands are allowed
## AC-057-02 — Destructive commands are not allowed
## AC-057-03 — Edits stay confined to specs
## AC-057-04 — Missing 10-tasks.md stops the driver
## AC-057-05 — Present artifacts let the driver continue
## AC-057-06 — Colour codes are removed, text kept
## AC-057-07 — Clean input is unchanged
## AC-057-08 — Tracked file with ESC byte fails
## AC-057-09 — Clean tracked files pass
## AC-057-10 — Untracked and out-of-scope files are ignored
## AC-057-11 — Autopilot path hands stages 2–5d to the driver
## AC-057-12 — Final line names --resume when archive missing

## Verification

## Evidence: scenario traceability

command: scripts/check-scenario-traceability.sh
exit: 0
at: 2026-12-25T11:07:11Z

Scenario IDs found: 12 live, 832 archived

PASS AC-057-01 — traced to a test
PASS AC-057-02 — traced to a test
PASS AC-057-03 — traced to a test
PASS AC-057-04 — traced to a test
PASS AC-057-05 — traced to a test
PASS AC-057-06 — traced to a test
PASS AC-057-07 — traced to a test
PASS AC-057-08 — traced to a test
PASS AC-057-09 — traced to a test
PASS AC-057-10 — traced to a test
PASS AC-057-11 — traced to a test
PASS AC-057-12 — traced to a test


✔ Scenario traceability check: every scenario traced, every reference resolves.

## Evidence: full test suite

command: bash -c make test-scripts 2>&1 | grep -E "^not ok|^1\.\." ; echo "not-ok lines above (none = green); make exit: ${PIPESTATUS[0]}"
exit: 0
at: 2026-12-25T11:07:13Z

1..1550
not-ok lines above (none = green); make exit: 0

## Evidence: complexity gate

command: scripts/check-agent-line-cap.sh
exit: 0
at: 2026-12-25T11:15:36Z

[OK] agents/spec-builder.md 83 lines (cap 120)
[OK] agents/spec-specifier.md 107 lines (cap 120)

All 2 agent prompt(s) within the 120-line cap.

## Evidence: design-principles gate

command: scripts/check-code-principles.sh -BaseRef main
exit: 0
at: 2026-12-25T11:15:36Z

PASS Complexity/KISS (python): no violations found

--- DRY ---

--- YAGNI ---
PASS YAGNI (go): no premature abstractions detected
PASS YAGNI (node): no premature abstractions detected
PASS YAGNI (python): no premature abstractions detected

--- SOLID ---
PASS SOLID-OCP (java): no large type-dispatch chains
PASS SOLID-OCP (go): no large type-dispatch chains
PASS SOLID-OCP (node): no large type-dispatch chains
PASS SOLID-OCP (python): no large type-dispatch chains
PASS SOLID-LSP (java): no heavy instanceof dispatch
PASS SOLID-LSP (node): no heavy instanceof dispatch
PASS SOLID-LSP (python): no heavy isinstance dispatch
PASS SOLID-ISP (java): no fat interfaces
PASS SOLID-ISP (node): no fat interfaces
PASS SOLID-ISP (python): no fat interfaces
PASS SOLID-DIP (java): no domain→infrastructure imports
PASS SOLID-DIP (go): no domain→infrastructure imports
PASS SOLID-DIP (node): no domain→infrastructure imports
PASS SOLID-DIP (python): no domain→infrastructure imports
PASS SOLID-DIP (rust): no domain→infrastructure imports

--- Component-per-file ---
PASS Component-per-file: no violations

--- Property tests ---
Property tests: skipped (project tier is mvp — production+ required)

--- Comments ---

--- Naming ---

--- Null discipline ---

---------------------------------------------
✔ Design-principles check: 0 FAIL(s), 0 WARN(s).

## Evidence: scenario-to-behavior spot check

command: manual spot check of AC-057-04 and AC-057-06 against scripts/tests/ac-057-unattended-run-hygiene.bats
exit: 0
at: 2026-12-25T00:00:00Z

AC-057-04 asserts non-zero exit, the stage-1 stderr line, and no builder call; AC-057-06 archives a report with ESC colour codes and asserts no 0x1B byte and the text PASS kept.
No unaccounted behavior found in the diff (extra: ESC bytes stripped from docs/changes/041, 044, 045; opencode.json and bridge parity; ADR 0038).

## Quality gates

# 057 — Build report


## Complexity summary

No new function exceeds cyclomatic complexity 6 (`strip_ansi` and `check-no-escape-bytes.sh` are linear; the stage-1 check adds two branches to `ensure_spec_artifacts`).

## Gate results

- traceability (`scripts/check-scenario-traceability.sh`): PASS, exit 0
- complexity-and-principles (`scripts/check-code-principles.sh -BaseRef main`): PASS, 0 FAIL / 0 WARN
- secrets (`scripts/check-no-hardcoded-secrets.sh`): PASS
- goal-contract: n/a (no `12-goal.md`)
- audit-trail (`scripts/check-audit-trail.sh 057-unattended-run-hygiene`): see final run below
- mutation: appended by `scripts/run-mutation.sh --evidence`

## Final test status

`make test-scripts`: no `not ok` lines; AC-057-01..12 all pass. Evidence in `25-verification.md`.

## Scope notes

Beyond the five tasks, required by existing gates: stripped ESC bytes from `docs/changes/041`, `044`, `045` (new gate would fail self-ci); mirrored specifier permissions into `opencode.json` and `templates/opencode.json.bridge` (`check-agent-loading.sh` parity); added `docs/adr/0038-unattended-run-hygiene.md` (check-pr-review requires an ADR with `agents/spec-*.md` changes). Kept the phrase "continue directly" in `commands/spec.md` (AC-035-09).

## Remediation record

Phase 1: none via driver (builder-local run). Local test failures (9 `not ok`) fixed in 3 rounds before final green; no phase counter exceeded.

## Mutation testing

command: /home/dbueno/projects/std-057/scripts/run-mutation.sh --tier mvp --risk standard --evidence specs/057-unattended-run-hygiene/30-report.md
exit: 0
at: 2026-12-25T11:24:34Z
score_covered: n/a
score_including_no_coverage: n/a
threshold: 80
verdict: SKIP
reason: skipped (tier: mvp)

Autopilot: true
Autopilot decisions: 3

## 32-final-audit.md

# 057 — Final audit

## Incomplete

- Mutation evidence (`## Mutation testing`) is appended by `scripts/run-mutation.sh`, not written by the builder.
- Gate runs not yet recorded through `scripts/record-gate-run.sh` / audit-trail evidence blocks (see `30-report.md`).

## Assumed without checking

- Opencode permission evaluation is last-match-wins: `"*": ask` is placed first in `permission.bash` so the specific `allow`/`deny` entries take effect. Not verified against a live opencode run.
- `sed -n *` still permits `sed -n 'w file'`; accepted per spec D2.

## Not exercised

- A real (non-stubbed) `opencode` stage-1 run through the driver.
- `.github/workflows/self-ci.yml` step was added but not run in GitHub Actions.

## 40-deploy.md

# Deploy evidence

Deploy URL: none
Build status: skip
Health check: skip
E2E: skip
Verdict: SKIPPED
Reason: Non-frontend repo — deploy verification not applicable
Checked at: 2026-12-25T11:32:35Z

## 45-decisions.md

# 057 — Autopilot decisions

## D1 — Name of the ESC-byte check
Condition: Acceptance criteria ambiguous — informal spec requires "a check" but names no script.
Options: new `scripts/check-no-escape-bytes.sh`; extend `scripts/check-specs-archived.sh`.
Chosen: new `scripts/check-no-escape-bytes.sh`, wired into self-ci.
Why: Single-purpose gate, isolated and easy to remove; does not change an existing gate's semantics.
Reversibility: Delete the script and its self-ci line.
At: 2026-12-25T00:00:00Z

## D2 — Exact read-only allow patterns
Condition: Acceptance criteria ambiguous — pattern syntax for the allowed commands unspecified.
Options: broad `sed *`; restricted `sed -n *`; per-command globs with trailing ` *`.
Chosen: `cat *`, `ls *`, `wc *`, `grep *`, `rg *`, `head *`, `sed -n *`, `git log*`, `git diff*`, `git show*`; catch-all stays `ask`.
Why: Most conservative — excludes `sed -i`; nothing beyond the informal list is allowed.
Reversibility: Edit frontmatter keys.
At: 2026-12-25T00:00:00Z

## D3 — ESC check scope
Condition: Acceptance criteria ambiguous — "tracked file" scope and stripping extent.
Options: all files on disk; `git ls-files` under `docs/changes/` and `specs/`.
Chosen: `git ls-files` under those two paths only; archive filter strips CSI sequences then any lone ESC byte.
Why: Matches informal text literally; avoids failing on local untracked scratch files.
Reversibility: Change the path list in the script.
At: 2026-12-25T00:00:00Z

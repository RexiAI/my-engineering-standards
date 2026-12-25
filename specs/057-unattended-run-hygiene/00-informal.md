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

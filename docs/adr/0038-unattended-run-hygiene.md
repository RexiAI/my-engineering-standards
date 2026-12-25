# Architecture Decision Record (ADR)

## Title

Unattended run hygiene: specifier read-only shell, stage-1 artifact check, ANSI-free archives

## Status

Proposed

## Context

Unattended (autopilot) runs stalled or leaked noise (spec 057): the specifier's
catch-all `bash: "*": ask` blocked on harmless reads; a stage 1 that exited 0
without writing `10-tasks.md` was only caught by a vague later message;
coloured gate output pasted into evidence put ESC bytes in `docs/changes/`
archives; and `/spec … autopilot` ran stages 2–5d inline instead of through the
deterministic driver.

## Decision

- `agents/spec-specifier.md` (and its opencode bridge copies) allow exactly ten
  read-only shell patterns; `git push*` stays denied and `"*"` stays `ask`.
  The catch-all is listed first so last-match-wins evaluation honours the
  specific rules.
- `scripts/run-spec-build.sh` fails with `stage 1 (spec-specifier) ended without
  specs/<slug>/10-tasks.md` when stage 1 leaves no task file.
- `scripts/archive-spec.sh` strips ANSI CSI sequences and lone ESC bytes;
  `scripts/check-no-escape-bytes.sh` (self-ci) fails when a tracked file under
  `docs/changes/` or `specs/` contains one.
- `/spec … autopilot` delegates stages 2–5d to `scripts/run-spec-build.sh` and
  prints a `--resume <slug>` final line when the archive is missing.

## Consequences

Fewer stalls and cleaner archives; `sed -n *` still permits `sed -n 'w file'`,
an accepted residual risk. Reversible by editing frontmatter keys and removing
the script and its self-ci line.

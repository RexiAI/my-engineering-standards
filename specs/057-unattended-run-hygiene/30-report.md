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

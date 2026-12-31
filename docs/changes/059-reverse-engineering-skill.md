# 059-reverse-engineering-skill

> Spec pipeline archive. Original source: `specs/059-reverse-engineering-skill/` (deleted by this script).
> Archived: 2026-12-31

## Original ask

# 059 — Vendor `reverse-engineering` skill (`zhaoxuya520/reverse-skill`)

## Goal
Vendor the audited `reverse-engineering` skill from `https://github.com/zhaoxuya520/reverse-skill`
(indexed on Skills Directory as `zhaoxuya520-reverse-engineering`, MIT license, pinned at commit
`b972ad0e90f26d8f044828f004da22a4a585da12`) into this repository under `skills/reverse-engineering/`,
following the same vendoring conventions used for `skills/hallmark/` and `skills/modern-web-guidance/`.

## Requirements
1. **Vendor the skill files under `skills/reverse-engineering/`**:
   - Copy `skills/reverse-engineering/` (all 25 Markdown files including `SKILL.md`, `references/`,
     and `dsl-vm-reverse/SKILL.md`) from `https://github.com/zhaoxuya520/reverse-skill` at commit
     `b972ad0e90f26d8f044828f004da22a4a585da12`.
   - Copy the upstream `LICENSE` file (MIT) to `skills/reverse-engineering/LICENSE`.
   - Strip the leading UTF-8 BOM (`U+FEFF`) from `skills/reverse-engineering/tools-advanced.md` so all
     files are clean UTF-8 without BOM.
   - Ensure no executable scripts, binaries, hooks, or symlinks are added under
     `skills/reverse-engineering/`.
   - Ensure `skills/reverse-engineering/SKILL.md` and `skills/reverse-engineering/dsl-vm-reverse/SKILL.md`
     pass `scripts/check-skills.sh` with 0 errors and 0 warnings (valid frontmatter, name matching
     parent directory, description <= 1024 chars, compatibility <= 500 chars, <= 500 lines, no nested
     `references/` links).

2. **Wire into repository documentation and references**:
   - Add an entry for `reverse-engineering` in `docs/OFFICIAL_REFERENCES.md` recording the upstream
     URL (`https://github.com/zhaoxuya520/reverse-skill`), Skills Directory listing
     (`https://www.skillsdirectory.com/skills/zhaoxuya520-reverse-engineering`), pinned commit SHA
     (`b972ad0e90f26d8f044828f004da22a4a585da12`), and MIT license.
   - Add `reverse-engineering/` to the `skills/` directory tree in `README.md`.
   - Add a bullet in `AGENTS.md` under `## Reading the Standards` pointing to
     `skills/reverse-engineering/SKILL.md` for binary, APK, WASM, firmware, and obfuscated target
     reverse-engineering tasks (noting offline-first analysis and avoiding uploading proprietary
     binaries to third-party web decompilers).

3. **Verification & Tests**:
   - Add bats acceptance tests under `scripts/tests/ac-059-reverse-engineering-skill.bats` covering
     all acceptance scenarios (vendored skill files and MIT `LICENSE` exist, no executable files or
     symlinks under `skills/reverse-engineering/`, no UTF-8 BOM in `tools-advanced.md`,
     `scripts/check-skills.sh`, `scripts/check-orchestration.sh`, `scripts/check-antigravity.sh`,
     and `scripts/check-no-hardcoded-secrets.sh` pass, and `docs/OFFICIAL_REFERENCES.md`, `README.md`,
     and `AGENTS.md` contain the expected references).
   - No UI surface is touched (`Design: skipped (no UI surface)`).

## Tasks

# Tasks — 059-reverse-engineering-skill

Design: skipped (no UI surface)

## Task 1 — Vendor `skills/reverse-engineering/` and upstream MIT license
- Copy all 25 Markdown files from `https://github.com/zhaoxuya520/reverse-skill` (`skills/reverse-engineering/`, commit `b972ad0e90f26d8f044828f004da22a4a585da12`) into `skills/reverse-engineering/`.
- Copy the upstream MIT `LICENSE` to `skills/reverse-engineering/LICENSE`.
- Strip the leading UTF-8 BOM (`U+FEFF`) from `skills/reverse-engineering/tools-advanced.md`.
- Confirm zero executable files, binaries, hooks, or symlinks exist under `skills/reverse-engineering/`.
- Confirm `scripts/check-skills.sh` exits 0 with 0 warnings for `skills/reverse-engineering/SKILL.md` and `skills/reverse-engineering/dsl-vm-reverse/SKILL.md`.
- Confirm `scripts/check-no-hardcoded-secrets.sh` exits 0.

## Task 2 — Wire `reverse-engineering` into repository documentation
- Add a `Reverse Engineering` provenance section in `docs/OFFICIAL_REFERENCES.md` naming `https://github.com/zhaoxuya520/reverse-skill`, `https://www.skillsdirectory.com/skills/zhaoxuya520-reverse-engineering`, commit `b972ad0e90f26d8f044828f004da22a4a585da12`, and `MIT` license.
- Add `reverse-engineering/` to the `skills/` tree in `README.md`.
- Add a bullet under `## Reading the Standards` in `AGENTS.md` referencing `skills/reverse-engineering/SKILL.md` with an offline-first reminder not to upload proprietary binaries to public web decompilers.

## Task 3 — Add acceptance tests and verify repository gates
- Add `scripts/tests/ac-059-reverse-engineering-skill.bats` with one `@test` per scenario ID (`AC-059-01` through `AC-059-07`).
- Confirm `scripts/check-orchestration.sh`, `scripts/check-antigravity.sh`, and `make validate-all` exit 0.

## Acceptance scenarios

## AC-059-01 — Vendored skill files and MIT license are present
## AC-059-02 — No executable files, symlinks, or UTF-8 BOM under vendored skill
## AC-059-03 — Skill validation and secrets gates pass
## AC-059-04 — Upstream provenance is recorded in OFFICIAL_REFERENCES.md
## AC-059-05 — README.md and AGENTS.md reference the skill
## AC-059-06 — Orchestration and Antigravity gates pass
## AC-059-07 — Full validation target passes

## Verification

# Verification — 059-reverse-engineering-skill

Verdict: PASS

No unaccounted behavior observed: all changes are scoped to vendoring `skills/reverse-engineering/`, adding its MIT `LICENSE`, wiring `docs/OFFICIAL_REFERENCES.md`, `README.md`, and `AGENTS.md`, and adding `scripts/tests/ac-059-reverse-engineering-skill.bats`.

## Evidence: scenario traceability

command: scripts/check-scenario-traceability.sh --spec 059-reverse-engineering-skill
exit: 0
at: 2026-12-31T16:27:28Z

```text
Scenario IDs found: 7 live, 854 archived
PASS AC-059-01 — traced to a test
PASS AC-059-02 — traced to a test
PASS AC-059-03 — traced to a test
PASS AC-059-04 — traced to a test
PASS AC-059-05 — traced to a test
PASS AC-059-06 — traced to a test
PASS AC-059-07 — traced to a test
✔ Scenario traceability check: every scenario traced, every reference resolves.
```

## Evidence: full test suite

command: bats scripts/tests/ac-059-reverse-engineering-skill.bats
exit: 0
at: 2026-12-31T16:27:28Z

```text
ac-059-reverse-engineering-skill.bats
 ✓ AC-059-01: vendored skill files and MIT license are present
 ✓ AC-059-02: no executable files, symlinks, or UTF-8 BOM under vendored skill
 ✓ AC-059-03: skill validation and secrets gates pass
 ✓ AC-059-04: upstream provenance is recorded in OFFICIAL_REFERENCES.md
 ✓ AC-059-05: README.md and AGENTS.md reference the skill
 ✓ AC-059-06: orchestration and Antigravity gates pass
 ✓ AC-059-07: full validation target passes
7 tests, 0 failures
```

## Evidence: complexity gate

command: scripts/check-code-principles.sh -BaseRef origin/main
exit: 0
at: 2026-12-31T16:27:28Z

```text
Checking design principles in: . (tier: mvp)
PASS Complexity/KISS (java): no violations found
PASS Complexity/KISS (python): no violations found
✔ Design-principles check: 0 FAIL(s), 0 WARN(s).
```

## Evidence: design-principles gate

command: scripts/check-code-principles.sh -BaseRef origin/main
exit: 0
at: 2026-12-31T16:27:28Z

```text
Checking design principles in: . (tier: mvp)
✔ Design-principles check: 0 FAIL(s), 0 WARN(s).
```

## Evidence: scenario-to-behavior spot check

command: make validate-all && scripts/check-no-hardcoded-secrets.sh
exit: 0
at: 2026-12-31T16:27:28Z

```text
All validations passed.
PASS check-no-hardcoded-secrets: no hardcoded credential values in agents, commands, scripts, docs, .github, config, templates, ci, skills, language-specific.
```

## Quality gates

# Report — 059-reverse-engineering-skill

Status: GREEN

## Summary
Vendored the audited `reverse-engineering` skill from `https://github.com/zhaoxuya520/reverse-skill`
(pinned at commit `b972ad0e90f26d8f044828f004da22a4a585da12`, MIT license) under
`skills/reverse-engineering/`, wired provenance and references into `docs/OFFICIAL_REFERENCES.md`,
`README.md`, and `AGENTS.md`, and added acceptance tests in
`scripts/tests/ac-059-reverse-engineering-skill.bats`.

## Complexity summary
No production application source code added; static Markdown documentation and bats tests only.
`scripts/check-code-principles.sh -BaseRef origin/main` reported 0 FAIL(s), 0 WARN(s).

## Gate results
- `traceability` (`scripts/check-scenario-traceability.sh --spec 059-reverse-engineering-skill`): PASS (exit 0, at 2026-12-31T16:27:28Z)
- `complexity-and-principles` (`scripts/check-code-principles.sh -BaseRef origin/main`): PASS (exit 0, at 2026-12-31T16:27:28Z)
- `ux-laws` (`scripts/check-ux-laws.sh`): PASS (exit 0, at 2026-12-31T16:27:28Z)
- `secrets` (`scripts/check-no-hardcoded-secrets.sh`): PASS (exit 0, at 2026-12-31T16:27:28Z)
- `goal-contract` (`scripts/check-goal-contract.sh 059-reverse-engineering-skill`): PASS (exit 0, at 2026-12-31T16:27:28Z)
- `audit-trail` (`scripts/check-audit-trail.sh 059-reverse-engineering-skill`): PASS (verified by build driver)

## Final test status
`bats scripts/tests/ac-059-reverse-engineering-skill.bats` — 7 tests, 0 failures.

## Remediation record
none

## Final audit resolution
- `## Incomplete`: none
- `## Assumed without checking`: none
- `## Not exercised`: live execution of third-party RE tools is out of scope for static Markdown skill vendoring; structural, security, and orchestration gates were all exercised.

## Mutation testing

command: /home/dbueno/projects/my-engineering-standards/scripts/run-mutation.sh --tier mvp --risk standard --evidence specs/059-reverse-engineering-skill/30-report.md
exit: 0
at: 2026-12-31T16:39:00Z
score_covered: n/a
score_including_no_coverage: n/a
threshold: 80
verdict: SKIP
reason: skipped (tier: mvp)

Autopilot: true
Autopilot decisions: 1

## 32-final-audit.md

# Final Audit — 059-reverse-engineering-skill

## Incomplete
- none

## Assumed without checking
- none

## Not exercised
- Live execution of third-party RE tools (Frida, angr, Ghidra, radare2) is out of scope; this spec vendors static Markdown skill documentation and verifies structural, security, and orchestration gates.

## 40-deploy.md

# Deploy evidence

Deploy URL: none
Build status: skip
Health check: skip
E2E: skip
Verdict: SKIPPED
Reason: Non-frontend repo — deploy verification not applicable
Checked at: 2026-12-31T16:42:01Z

## 45-decisions.md

Condition: Spec artifacts missing in autopilot build
Options: Stop or run Stage 1 (spec-specifier)
Chosen: Run Stage 1 (spec-specifier) from 00-informal.md
Why: Autopilot disposition for missing 10-tasks.md when 00-informal.md exists
Reversibility: Reversible via PR review
At: 2026-12-31T16:26:00Z


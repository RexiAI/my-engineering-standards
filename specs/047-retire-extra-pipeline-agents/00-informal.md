# 047 — Retire extra pipeline agents and convert evidence stages to scripts

Status: informal spec (Part 2 of 2). **Ships in the same PR as Part 1**
(`spec/046-one-agent-per-task`). Depends on
`specs/046-one-agent-per-task/` (ADR, capability config, resolver, split guard,
risk profile). Calibration lives in `specs/048-harness-calibration/`.

## Why this task exists

Part 1 (`specs/046-one-agent-per-task/`) landed the ADR, per-machine capability
config, single-owner resolver (with Decision D2: `frontier` resolves to `single`
on every conformance tier), split strength guard, and risk detector.

This spec executes the cast shrink itself:
- Absorb `spec-coder` and `spec-refactorer` into one implementing agent,
  `spec-builder`.
- Retire `spec-coder`, `spec-refactorer`, `spec-mutation-runner`,
  `spec-deployer`, and `spec-ux`, shrinking the model roster and updating every
  gate script and live-repo bats suite that references them.
- Convert mutation testing, deploy verification, and archiving into scripted
  evidence producers with unchanged artifact contracts.
- Fold UX into a conditional `skills/design-read/SKILL.md` loaded by
  `spec-specifier`.
- Reduce `commands/build.md` to a thin dispatcher (with `.agents/skills/build/SKILL.md`
  as a trigger-only pointer), strip boosters/gate rituals from prompts, and add
  secret-redacted `35-harness-issues.md` reporting for `/autopilot`.
- Reconcile all docs and command surfaces, and prove all four surviving agents
  load in OpenCode via `{file:agents/<name>.md}` references with a blocking
  self-ci probe (amending ADR 0030).

## Scope

- New: `agents/spec-builder.md`, `docs/spec-pipeline/builder.md`,
  `docs/spec-pipeline/retired-agent-map.md`, `skills/design-read/SKILL.md`,
  `skills/design-read/references/ux.md`, `scripts/record-harness-issue.sh`,
  `scripts/check-agent-loading.sh`, `docs/adr/0032-opencode-agent-loadability.md`.
- Deleted: `agents/spec-coder.md`, `agents/spec-refactorer.md`,
  `agents/spec-mutation-runner.md`, `agents/spec-deployer.md`,
  `agents/spec-ux.md`.
- Updated: model roster (`scripts/model-env.*`, `opencode.json`,
  `templates/opencode.json.bridge`, `config/model.local.env.example`), 8 gate
  and selftest scripts, 18 live-repo bats suites, `scripts/run-mutation.sh`,
  `scripts/verify-production-deploy.sh`, `scripts/archive-spec.sh`,
  `scripts/autopilot-report.sh`, `commands/{spec,build,autopilot}.md`,
  `.agents/skills/{spec,build,autopilot}/SKILL.md`, `AGENTS.md`, `README.md`,
  `docs/{SPEC_PIPELINE,GOVERNANCE,ANTIGRAVITY}.md`,
  `docs/spec-pipeline/{harness-modes,lite-mode,audit-contract,mutation-runner,deployer,ux,model-config}.md`,
  and `.github/workflows/self-ci.yml`.

## Non-goals

- No gate, threshold, or conformance-tier change (complexity ≤ 6, mutation 80,
  remediation max 3 per phase unchanged).
- No model or provider ids in general docs.
- No change to the commit/push carve-out (`spec-pr-opener` remains the sole T2
  agent), never-list, or human gate in normal mode.
- No token/time budget signal or calibration experiment (both owned by
  `specs/048-harness-calibration/`).

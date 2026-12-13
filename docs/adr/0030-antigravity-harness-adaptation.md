# Architecture Decision Record (ADR)

## Title

Pure-symlink Antigravity adaptation: native subagent frontmatter, skills manifest, and PreToolUse safety hooks

## Status

Proposed

## Context

This repository and its child consumers originally targeted OpenCode:
`AGENTS.md` for rules, `skills/*/SKILL.md` and `language-specific/*/SKILL.md` for
progressive-disclosure skills, `agents/*.md` (and `agents-optional/*.md`) for
subagents, `commands/*.md` for `/spec`, `/build`, and `/autopilot`, and
`opencode.json` for repo-level bash guardrails. Meanwhile, headless GitHub
Actions (`ci-pr-review.yml`) invokes the pinned OpenCode CLI binary on
`agents/pr-review.md`.

Adopting Google Antigravity (`agy` CLI, Antigravity IDE, and Antigravity 2.0) as
the interactive development harness raised the question of how to expose
subagents, skills, slash commands, and safety guardrails without duplicating
files or introducing sync scripts that can drift when `.standards` submodules are
updated:

1. **Subagent frontmatter and symlinks.** Antigravity discovers subagents under
   `.agents/agents/<name>.md` (following directory symlinks) and expects `name`,
   `description`, `subagent: true`, `mainAgent: false`, and `tools: [...]`
   (`[]string`). Antigravity ignores OpenCode's `mode` and `permission` keys,
   while OpenCode drops agents that declare `tools` as a YAML list. However,
   read-only agents (`pr-review` and `voice-concierge`) can omit `tools:`, giving
   them Antigravity's read-only default toolset while remaining valid in
   headless OpenCode runs.
2. **Slash commands as skills.** Antigravity exposes `SKILL.md` definitions as
   `/<name>` slash commands. Hosting `/spec`, `/build`, and `/autopilot` in
   `.agents/skills/<name>/SKILL.md` and mounting `skills/` and
   `language-specific/` via `.agents/skills.json` avoids duplicating any of the
   20 shared skills.
3. **Harness-enforced safety guardrails.** Repo-level T3 prohibitions (no
   force-push, no push to `main`/`master`, no remote branch deletion, no
   `git branch -D`, no `git tag`, no `vercel deploy`) and T2 confirmation
   checkpoints (`git commit`, `git push`) require an Antigravity `PreToolUse`
   hook in `.agents/hooks.json`.

## Decision

Adapt the repository to Antigravity using **pure symlinks and JSON manifests**,
with no sync or code-generation script:

1. **Native Antigravity frontmatter in `agents/*.md` and `agents-optional/*.md`
   with `.agents/agents -> ../agents`.** Write/command-capable subagents declare
   `name`, `subagent: true`, `mainAgent: false`, and explicit `tools: [...]`
   directly in `agents/*.md` (and `agents-optional/*.md`), preserving existing
   `mode` and `permission` metadata and the 120-line prompt cap (ADR 0024) and
   carrying no `model:` key (ADR 0011). Read-only `pr-review.md` and
   `voice-concierge.md` omit `tools:` so they stay read-only in Antigravity and
   continue loading in headless OpenCode CI (`ci-pr-review.yml`).
2. **`.agents/skills.json` + `.agents/skills/{spec,build,autopilot}/SKILL.md`.**
   `.agents/skills.json` mounts `skills` and `language-specific` in place, and
   `.agents/skills/` defines `/spec`, `/build`, and `/autopilot`.
3. **Portable `.agents/hooks.json` + `scripts/antigravity-pretool-guard.sh`.**
   The `PreToolUse` hook resolves `../scripts/antigravity-pretool-guard.sh` in
   this repository and `../.standards/scripts/antigravity-pretool-guard.sh` when
   symlinked in a child repository, enforcing T3 `deny` and T2 `ask` decisions
   in strict `protojson`.
4. **Symlinked child-repo bootstrap (`--with-antigravity`).**
   `scripts/capabilities.tsv` adds `agent-antigravity` (`baseline=no`), which
   copies `templates/antigravity-skills.json.bridge` to `.agents/skills.json`
   and symlinks `.agents/agents`, `.agents/skills`, and `.agents/hooks.json`
   into `.standards/` (or copies them when `--copy-agents` is passed). When
   combined with `--with-media`, `.agents/agents.json` registers
   `.standards/agents-optional` in place.

### Alternatives Considered

| Alternative | Pros | Cons |
|-------------|------|------|
| Code-generation / sync script (`sync-antigravity.sh`) copying `.agents/agents/*.md` | Preserves interactive OpenCode subagents alongside Antigravity | Duplicates agent files in git, requires manual re-sync on edits and child submodule bumps |
| Hand-maintain two separate agent directories | No frontmatter sharing | Guaranteed prompt drift across 16 agent definitions |
| Rely on `AGENTS.md` prose without `.agents/hooks.json` | Fewer files | Loses mechanical T3 command blocking (`git push --force`, push to `main`, `git tag`) in Antigravity |

## Consequences

- Zero sync script and zero duplicated agent or skill files: `.agents/agents` in
  this repo and `.agents/{agents,skills,hooks.json}` in child repos are pure
  symlinks that update automatically when `.standards` is bumped.
- Interactive OpenCode sessions no longer load the `tools: [...]` subagents,
  while headless OpenCode CI (`ci-pr-review.yml`) and `model-env` checks
  continue to work unchanged.

## Compliance

`scripts/check-antigravity.sh` (including `--self-test`) runs in
`.github/workflows/self-ci.yml` and verifies:
- `.agents/skills.json` and `.agents/hooks.json` parse as JSON and resolve their
  paths and executable `PreToolUse` guard script;
- `.agents/agents` is a symlink to `../agents` in this repo (never a duplicate
  copy), and every agent in `agents/` and `agents-optional/` passes Antigravity
  frontmatter, tool-scoping, and ADR 0011 model-agnosticism checks;
- `.agents/skills/{spec,build,autopilot}/SKILL.md` pass Agent Skills checks;
- `scripts/antigravity-pretool-guard.sh` passes live `PreToolUse` behavioral
  probes from `.agents/` cwd.

## Notes

- 2026-12-11: Decision recorded for pure-symlink Antigravity adaptation.

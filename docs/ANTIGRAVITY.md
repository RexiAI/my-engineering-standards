# Antigravity Harness Adaptation

This repository supports **Google Antigravity** (`agy` CLI, Antigravity IDE, and
Antigravity 2.0) natively via **pure symlinks and JSON discovery manifests**
(see `docs/adr/0030-antigravity-harness-adaptation.md`) — with zero code-generation
or sync scripts.

---

## Architecture Mapping

| Capability | Canonical Source | Workspace Surface |
|---|---|---|
| **Rules** | `AGENTS.md` | Loaded automatically via hierarchical `AGENTS.md` discovery (`<24 KB` cap) |
| **Shared & Language Skills** | `skills/*/SKILL.md`<br>`language-specific/*/SKILL.md` | `.agents/skills.json` mounts `skills` and `language-specific` in place |
| **Pipeline Slash Commands** | `.agents/skills/{spec,build,autopilot}/SKILL.md` | Discovered directly as `/spec`, `/build`, and `/autopilot` |
| **Subagents** | `agents/*.md` (+ opt-in `agents-optional/*.md`) | `.agents/agents -> ../agents` directory symlink (`invoke_subagent` / `run_workflow`) |
| **Safety Guardrails** | `scripts/antigravity-pretool-guard.sh` | `.agents/hooks.json` (`PreToolUse`) + explicit subagent `tools: [...]` |

---

## Pure-Symlink Subagent Layout

Canonical agent definitions in `agents/*.md` (and `agents-optional/*.md`) carry
Antigravity frontmatter directly, and `.agents/agents` is a directory symlink
to `../agents` (matching `.opencode/agents -> ../agents`):

- `name`: matches the canonical agent filename stem.
- `description`: summary of the subagent's role and pipeline stage.
- `subagent: true` and `mainAgent`: `spec-pipeline` sets `mainAgent: true` so it
  can be selected as a primary session agent (matching its OpenCode `mode: primary`);
  all other definitions set `mainAgent: false` so they register as invocable
  background subagents without replacing the primary session agent.
- `tools`:
  - Write- and test-capable subagents (`spec-specifier`, `spec-builder`,
    `spec-verifier`, `spec-pr-opener`, `spec-pipeline`, `e2e-runner`, and opt-in
    `agents-optional/media-*.md`) declare
    `tools: [read_file, edit_file, write_file, run_command, manage_task, search_web]`.
  - The orchestrator `spec-pipeline` (`mainAgent: true`) additionally declares
    `invoke_subagent`: when it is the primary session agent, `tools:` is the
    session's whole toolset, and without it the orchestrator cannot start any
    stage subagent. `scripts/check-antigravity.sh` requires it there and
    rejects it on every other agent (stage agents never delegate).
  - Read-only T0 agents (`pr-review` and opt-in `voice-concierge`) omit `tools:`,
    which gives them Antigravity's read-only default toolset while preserving
    headless OpenCode CLI compatibility for GitHub Actions (`ci-pr-review.yml`)
    and the voice console.
- **Model-agnosticism (`ADR 0011`)**: No agent pins a `model:` key. Subagents
  inherit the active session model by default; callers may pass Antigravity's
  abstract model tiers (`inherit`, `flash_lite`, `flash`, `pro`) to
  `invoke_subagent` or `run_workflow` per `docs/spec-pipeline/model-config.md`.
- **OpenCode surface (`ADR 0033`)**: OpenCode rejects the Antigravity `tools:`
  list, so it loads `spec-specifier`, `spec-builder`, `spec-verifier`, and
  `spec-pr-opener` from `opencode.json` `agent.<name>` entries whose `prompt` is
  a `{file:agents/<name>.md}` reference (and a child-relative
  `{file:.standards/agents/<name>.md}` reference in the bridge template). The
  canonical prompt stays in `agents/<name>.md`; the config entry copies the
  permission rules and no prose.

---

## Running the Spec Pipeline in Antigravity

Open the repository in `agy`, Antigravity IDE, or Antigravity 2.0. The three
pipeline entry points live in `.agents/skills/` and are available directly as
slash commands:

1. **`/spec <slug, path, or informal spec text>`**
   Runs `scripts/judgment-preflight.sh` and `scripts/autopilot-trigger.sh`,
   creates or locates `specs/NNN-slug/00-informal.md`, delegates Stage 1 to
   `spec-specifier` via `invoke_subagent`, and pauses at the human review gate.
   The specifier loads `skills/design-read/SKILL.md` only when the informal spec
   names a UI surface; there is no separate UX stage or agent.
2. **`/build <NNN-slug> [lite|full]`**
   Resolves the pipeline profile via `scripts/resolve-pipeline-mode.sh`, the
   single owner of the decision (rules: `docs/spec-pipeline/harness-modes.md`),
   and delegates Stages 2–5 sequentially via `invoke_subagent`, enforcing the
   bounded max-3 remediation loops across Phase 1 (pre-PR local/design gates),
   Phase 2 (post-PR CI checks), and Phase 3 (live preview deploy verification),
   ending in an archived spec and draft PR.
3. **`/autopilot <slug> [<slug> ...]`**
   Runs a queue of spec slugs end-to-end without pausing at the human review
   gate, resolving asks via the documented disposition table in
   `docs/SPEC_PIPELINE.md`, recording every decision via
   `scripts/autopilot-decisions.sh`, stopping at the first hard stop, and
   writing the morning report via `scripts/autopilot-report.sh`.

> **Note on `invoke_subagent` vs `run_workflow`:** Interactive runs default to
> `invoke_subagent` so `ask` checkpoints (such as `git push` confirmation) can
> prompt the user. When workspace command permissions are pre-granted for
> unattended autopilot runs, Antigravity's Python `run_workflow` tool can also
> orchestrate `agent(type_name="spec-...", ...)` stages programmatically.

---

## `PreToolUse` Safety Guardrails (`.agents/hooks.json`)

`.agents/hooks.json` registers `scripts/antigravity-pretool-guard.sh` on
`PreToolUse` for `run_command`, `edit_file`, and `write_file` (resolving
`../scripts/antigravity-pretool-guard.sh` in this repo and
`../.standards/scripts/antigravity-pretool-guard.sh` when symlinked in child
repos), enforcing parity with `opencode.json` and `docs/GOVERNANCE.md`:

- **Hard `deny` (T3 prohibitions)**:
  - `git push --force`, `-f`, `--force-with-lease`, or `+refspec`
  - Pushing to `main` or `master` (explicit refspec or bare `git push` while checked out on `main`/`master`)
  - Deleting remote branches (`git push --delete`, `git push <remote> :<ref>`)
  - Force-deleting local branches (`git branch -D`, `git branch --delete --force`)
  - Any `git tag` invocation (Semantic Release CI owns versioning)
  - Direct `vercel deploy` / `vercel --prod` calls (ADR 0008)
  - Staging `.envrc`, `config/agent.local.env`, or `config/model.local.env`, or editing `config/agent.local.env` via file tools
- **Confirmation `ask` (T2 checkpoints)**:
  - `git commit` and non-main `git push`
  - Direct edits to gate-configuration files (`check-code-principles.sh`, `pmd*.xml`, `*golangci*.yml`, `.eslintrc*`, `eslint.config.*`)

---

## Bootstrapping Child Repositories

Child repositories that mount this repo as `.standards/` wire Antigravity via
`scripts/bootstrap.sh`:

```bash
# Symlink .agents/{agents,skills,hooks.json} into .standards/ + write .agents/skills.json:
./.standards/scripts/bootstrap.sh --with-antigravity

# Include optional media & voice subagents via .agents/agents.json:
./.standards/scripts/bootstrap.sh --with-antigravity --with-media

# Editable copies instead of symlinks:
./.standards/scripts/bootstrap.sh --with-antigravity --copy-agents
```

Because `--with-antigravity` uses symlinks by default (matching `.opencode/`),
bumping the `.standards` git submodule in a child repository updates all
subagents, pipeline skills, and `PreToolUse` hooks automatically with no sync
command required.

---

## Mechanical Validation

`scripts/check-antigravity.sh` (and `scripts/check-antigravity.sh --self-test`)
validates JSON manifests, symlink integrity, subagent frontmatter, tool scoping,
ADR 0011 model-agnosticism, skill compliance, and live `PreToolUse` guardrail
responses on every push and pull request in `.github/workflows/self-ci.yml`.

# Architecture Decision Record (ADR)

## Title

Dual agent surface: Antigravity keeps the canonical prompt, OpenCode loads a config-defined prompt reference

## Status

Proposed

## Context

ADR 0030 exposes the same `agents/*.md` files to both harnesses through symlinks.
That works for Antigravity, which requires `tools: [...]` on every write-capable
subagent, but OpenCode rejects the same file: it expects `tools` to be an object
and fails configuration loading when it is a YAML list. Interactive OpenCode
therefore drops the four pipeline agents, and the split profile assigned to the
fast/OpenCode class cannot run on the surface it was designed for. The canonical
prompt must stay in one place, and a child repository mounting this repo as
`.standards/` must load the same agents.

## Decision

Keep the canonical prompt in exactly one file, `agents/<name>.md`, and give
OpenCode a second, config-defined definition per agent in `opencode.json` and
`templates/opencode.json.bridge`:

- the definition carries `prompt: "{file:agents/<name>.md}"` (the mechanism
  ADR 0018 already uses for the media agents), with a child-relative
  `.standards/agents/<name>.md` reference in the bridge;
- it carries the same `{env:SPEC_*_MODEL}` model reference and no literal model
  id;
- it copies every `permission` rule from the canonical frontmatter key for key,
  so the surface OpenCode loads has the same deny/allow semantics as the
  Antigravity surface;
- it carries no inline prompt body and no `tools` key.

The Antigravity file is unchanged and keeps its `tools:` list, `subagent: true`,
and `mainAgent: false`.

### Alternatives Considered

| Alternative | Pros | Cons |
|-------------|------|------|
| Drop the `tools:` list from `agents/*.md` | One file loads in both harnesses | Loses Antigravity's per-subagent tool scoping, the only structural limit on a write-capable subagent |
| Duplicate the prompt text across Antigravity and OpenCode surfaces | Both surfaces are self-contained | Prompt drift is guaranteed; the two copies diverge on the first edit, and the repo's single-source rule is broken |
| Add a sync/generation script that rewrites one surface from the other | One authored source | A generated file must be committed or regenerated on every checkout; child submodule bumps and edits can leave it stale, and ADR 0030 rejected code generation for the same reason |

## Consequences

- The canonical prompt stays in `agents/<name>.md`; neither surface contains a
  copied prose body.
- OpenCode loads the four pipeline agents through its own config even though its
  runtime rejects the Antigravity `tools:` list.
- The permission rules exist twice by necessity (frontmatter and config), so a
  new rule must be added in both places. `scripts/check-agent-loading.sh` makes
  a missing rule a gate failure rather than a silent gap.
- A local checkout whose `.opencode/agents` symlink points at `agents/` still
  exposes the Antigravity shape to OpenCode; the pinned runtime probe runs in a
  scratch project and CI has no such symlink.

## Compliance

`scripts/check-agent-loading.sh` (and its `--self-test`) runs in
`.github/workflows/self-ci.yml` without `continue-on-error`. It proves, per
agent, that an OpenCode-loadable definition exists, that its `prompt` is the
canonical `{file:...}` reference with an empty extracted body, and that every
canonical permission rule exists with the same value. The self-test rejects a
tools-list-only fixture with no OpenCode surface and accepts a config-reference
fixture. The same workflow runs the runtime probe with the pinned OpenCode
binary as a blocking step in the job that installs it.

## Notes

- 2026-12-13: Decision recorded for the Antigravity/OpenCode dual-surface split
  required by spec 047.

# Architecture Decision Record (ADR)

## Title

The spec-pipeline orchestrator declares `invoke_subagent`; stage agents never do

## Status

Proposed

## Context

ADR 0030 gives every write-capable agent the same Antigravity
`tools: [read_file, edit_file, write_file, run_command, manage_task, search_web]`
list, and `scripts/check-antigravity.sh` rejected any other tool. `spec-pipeline`
is the only `mainAgent: true` agent: when it runs as the primary session agent,
its `tools:` list is the session's entire toolset. Without `invoke_subagent` it
cannot start `spec-specifier` or any later stage, while `docs/SPEC_PIPELINE.md`
forbids it from doing a stage itself. A child repository hit exactly this
deadlock on `/spec`: the orchestrator could only message agents that already
existed and stopped. Its prompt also named only OpenCode's `task` tool.

## Decision

- `agents/spec-pipeline.md` adds `invoke_subagent` to its `tools:` list, and its
  prompt names the delegation tool per harness (`invoke_subagent` in
  Antigravity, `task` in OpenCode), stopping explicitly when neither exists.
- `scripts/check-antigravity.sh` allows `invoke_subagent` only on the
  orchestrator, requires it there, and rejects it on every other agent, so a
  stage agent cannot spawn helpers outside the fixed cast of ADR 0032.

### Alternatives Considered

| Alternative | Pros | Cons |
|-------------|------|------|
| Omit `tools:` on `spec-pipeline` | Inherits the full session toolset | Loses the structural tool scoping ADR 0030 relies on, and the gate's write-agent rule |
| Allow the stage to run inline when delegation is unavailable | Never deadlocks | Breaks the one-agent-per-stage separation the Verifier's independence depends on |
| Allow `invoke_subagent` on every agent | Simplest gate | Lets stage agents spawn helpers outside ADR 0032's fixed agent cast |

## Consequences

- `/spec`, `/build`, and `/autopilot` can delegate when `spec-pipeline` is the
  primary session agent.
- The gate now fails if the orchestrator loses the tool or a stage agent gains it.
- OpenCode behavior is unchanged: `agents/spec-pipeline.md` already carried a
  `tools:` list, and adding one entry does not change its shape. OpenCode
  delegates through its own `task` tool, which the prompt now names.

## Compliance

`scripts/check-antigravity.sh` (and its `--self-test`, cases 3b and 3c) runs in
`.github/workflows/self-ci.yml`.

## Notes

- 2026-12-14: Recorded after the receptionista-ai `/spec` deadlock.

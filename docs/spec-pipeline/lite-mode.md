# Lite mode (superseded)

Index: `docs/SPEC_PIPELINE.md §Lite mode`.
ADR: `docs/adr/0020-pipeline-lite-mode.md`, amended by
`docs/adr/0032-one-agent-per-task.md`, and superseded by
`docs/adr/0035-two-agent-spec-pipeline.md`.

The two-agent spec pipeline (ADR 0035) retired the `single`/`split` capability
resolver and the `spec-verifier` agent. Every run now uses the two LLM agents
(`spec-specifier` and `spec-builder`) backed by deterministic scripts
(`scripts/run-spec-build.sh`, local/design gates, `scripts/run-mutation.sh`, and
`scripts/open-spec-pr.sh`). High risk adds deterministic gates and mandatory
human review, never an extra agent.

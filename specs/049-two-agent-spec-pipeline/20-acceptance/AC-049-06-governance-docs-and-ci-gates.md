# AC-049-06: Update Governance, Pipeline Docs, ADR index, and Self-CI gates

## AC-049-23 — `docs/GOVERNANCE.md` updates T2 carve-out and agent-to-tier table
Given `docs/GOVERNANCE.md`
When `§Trust Tiers` and `### Agent-to-tier mapping` are inspected
Then the sole T2 remote-write carve-out is assigned to `scripts/open-spec-pr.sh`
And `spec-pipeline`, `spec-verifier`, and `spec-pr-opener` are absent from the agent-to-tier table
And `spec-specifier` (T1) and `spec-builder` (T1) remain listed.

## AC-049-24 — Pipeline docs, `AGENTS.md`, `docs/ANTIGRAVITY.md`, and ADR index reflect the 2-agent architecture
Given `docs/SPEC_PIPELINE.md`, `AGENTS.md`, `docs/ANTIGRAVITY.md`, and `docs/adr/README.md`
When these files are inspected
Then `docs/SPEC_PIPELINE.md` lists only `spec-specifier` and `spec-builder` as LLM agents, with `scripts/open-spec-pr.sh` and `scripts/run-spec-build.sh` owning PR and build orchestration
And `AGENTS.md` and `docs/ANTIGRAVITY.md` assign the commit/push carve-out to `scripts/open-spec-pr.sh`
And `docs/adr/README.md` indexes `0035-two-agent-spec-pipeline.md`.

## AC-049-25 — Core orchestration, model-env, antigravity, line-cap, skills, and doc-section-refs gates exit 0
Given the completed 2-agent repository state
When `scripts/check-orchestration.sh`, `scripts/check-model-env.sh`, `scripts/check-antigravity.sh`, `scripts/check-agent-line-cap.sh`, `scripts/check-skills.sh`, and `scripts/check-doc-section-refs.sh` are executed
Then every script exits 0.

## AC-049-26 — Governance, matrix, remediation-budget, and post-PR CI checks exit 0
Given the completed 2-agent repository state
When `scripts/check-governance.sh`, `scripts/check-stop-and-ask-matrix.sh`, `scripts/check-remediation-budget.sh`, `scripts/check-post-pr-ci-loop.sh`, `scripts/check-agent-loading.sh`, and `scripts/check-agent-evals.sh` are executed
Then every script exits 0.

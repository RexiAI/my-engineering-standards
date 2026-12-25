# Architecture Decision Records (ADR) Index

Architecture Decision Records are indexed here, one per file, named
`NNNN-slug.md` (zero-padded sequence + slug), per `templates/ADR.md` — the
mandated template. ADRs follow the lifecycle in
`docs/GIT_WORKFLOW.md §Architecture Decision Records (ADRs)`:
Proposed → Accepted → Deprecated → Superseded.

| ADR  | Title                                                                                                                                                                | Status   |
| ---- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------- |
| 0001 | [Pure direnv dotenv for spec-pipeline model configuration and credentials](0001-direnv-model-env.md)                                                                 | Accepted |
| 0002 | [Provider-agnostic general documentation](0002-provider-agnostic-docs.md)                                                                                            | Accepted |
| 0003 | [Provider-agnostic PR-review wiring](0003-provider-agnostic-pr-review.md)                                                                                            | Accepted — decisions 2–3 superseded by 0023 |
| 0004 | [Typed-judgment layer: opt-in fast-path for probabilistic classification](0004-typed-judgment-layer.md)                                                              | Accepted |
| 0005 | [Local judgment backend: an optional self-hosted compute backend for the typed-judgment layer](0005-local-judgment-backend.md)                                       | Accepted |
| 0006 | [Extend the gate catalog to Python and Rust without adding gate names](0006-python-rust-gate-coverage.md)                                                            | Proposed |
| 0007 | [Media agent family (image, video, voice, producer)](0007-media-agent-family.md)                                                                                     | Superseded by 0016; amended by 0018 |
| 0008 | [Vercel deploy lane: a spec-deployer stage (5c), the 40-deploy.md gate artifact, and a split pipeline tail (5a/5b/5c/5d)](0008-vercel-deploy-lane.md) | Accepted |
| 0009 | [Judgment consumer contract and AC-024-01-12 base-ref semantics](0009-judgment-consumer-contract-and-gate-base-ref.md) | Accepted |
| 0010 | [Stage-split deploy-artifact gate: --require-deploy for the stage-5d final run](0010-audit-trail-require-deploy-flag.md) | Accepted |
| 0011 | [Mechanical gate for model-agnostic agent definitions](0011-agent-model-agnostic-gate.md) | Proposed |
| 0012 | [Structural cleanliness rules and opt-in god-file enforcement](0012-structural-cleanliness-gates.md) | Proposed |
| 0013 | [Clean Code comment hygiene and naming gates](0013-clean-code-comment-gates.md) | Proposed |
| 0014 | [Judgment consumer contract: exit-10 = stock procedure, fail-open preflight, payload cap, four-way fallback reasons](0014-judgment-consumer-contract-fail-open-preflight.md) | Accepted |
| 0015 | [Autopilot mode: choose-default-record-continue for unattended pipeline queue runs](0015-autopilot-mode.md) | Accepted |
| 0016 | [Provider-agnostic media agent family: global opencode agents driving a user-configured backend contract](0016-provider-agnostic-media-agents.md) | Accepted |
| 0017 | [Single source of truth for spec-pipeline rules](0017-pipeline-agent-single-source.md) | Accepted |
| 0018 | [Media agents are opt-in: relocate the family to agents-optional/ and load it per repo through --with-media](0018-media-agents-opt-in.md) | Accepted |
| 0019 | [spec-ux enforces Laws of UX as checkable consequences](0019-spec-ux-design-laws.md) | Proposed |
| 0020 | [Pipeline lite mode: a mechanically selected short stage set for small specs](0020-pipeline-lite-mode.md) | Proposed — amended by 0032 |
| 0021 | [Make the pipeline's own gates fail safely and report truthfully](0021-pipeline-gate-fail-safely.md) | Accepted |
| 0022 | [Agent eval harness](0022-agent-eval-harness.md) | Proposed |
| 0023 | [PR review defaults to DeepSeek official](0023-pr-review-deepseek-official.md) | Proposed |
| 0024 | [Agent prompt line cap: procedure lives in stage docs and scripts, not in the prompt](0024-agent-prompt-line-cap.md) | Accepted |
| 0025 | [Agent test output: filtered capture and reuse of an unchanged run](0025-agent-test-output-and-run-reuse.md) | Accepted |
| 0026 | [Voice console: a half-duplex operator surface with a structural never-list](0026-voice-console.md) | Accepted |
| 0027 | [Telemetry ledger stays committed: the PR Opener commits runs.jsonl](0027-runs-jsonl-committed.md) | Accepted |
| 0028 | [Bound and scope mutation runs](0028-bounded-mutation-runs.md) | Proposed |
| 0029 | [Scope scenario traceability to the spec under verification](0029-traceability-spec-scope.md) | Proposed |
| 0030 | [Pure-symlink Antigravity adaptation: native subagent frontmatter, skills manifest, and PreToolUse safety hooks](0030-antigravity-harness-adaptation.md) | Proposed — amended by 0033 |
| 0031 | [PR size gate and review-gated auto-merge through GitHub native auto-merge](0031-pr-size-gate-and-review-gated-auto-merge.md) | Proposed |
| 0032 | [One implementing agent per task; split only when the model needs it](0032-one-agent-per-task.md) | Proposed |
| 0033 | [Dual agent surface: Antigravity keeps the canonical prompt, OpenCode loads a config-defined prompt reference](0033-opencode-agent-loadability.md) | Proposed |
| 0034 | [The spec-pipeline orchestrator declares `invoke_subagent`; stage agents never do](0034-orchestrator-delegation-tool.md) | Proposed — superseded by 0035 |
| 0035 | [Two-agent spec pipeline: retire orchestrator, verifier, and PR-opener agents](0035-two-agent-spec-pipeline.md) | Proposed |
| 0036 | [Goal-driven development as a bounded inner loop inside the spec pipeline](0036-goal-driven-pipeline-mode.md) | Proposed |
| 0037 | [Child-repo gate defaults: principles budget, god-file ratchet, stack-detected tests, bridge preflight](0037-child-repo-gate-defaults.md) | Proposed |
| 0038 | [Unattended run hygiene: specifier read-only shell, stage-1 artifact check, ANSI-free archives](0038-unattended-run-hygiene.md) | Proposed |

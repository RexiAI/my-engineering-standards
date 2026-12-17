# AC-049-05: Retire capability-resolver machinery and harden `spec-builder`

## AC-049-20 — Capability-resolver script, check, and config are removed and unreferenced
Given the repository after Task 5
When checking for capability-resolver files and references
Then `scripts/resolve-pipeline-mode.sh`, `scripts/check-capability-env.sh`, and `config/capability.local.env.example` do not exist
And `.github/workflows/self-ci.yml`, `commands/`, `.agents/skills/`, `agents/`, and `docs/SPEC_PIPELINE.md` contain zero references to `resolve-pipeline-mode.sh` or `check-capability-env.sh`.

## AC-049-21 — `spec-builder` edit deny list protects `open-spec-pr.sh` and `run-spec-build.sh`
Given `agents/spec-builder.md`, `opencode.json`, and `scripts/antigravity-pretool-guard.sh`
When `spec-builder`'s edit permissions and pretool guard rules are inspected
Then both `scripts/open-spec-pr.sh` and `scripts/run-spec-build.sh` are explicitly denied for `spec-builder` in all three files
And `spec-builder` retains its read deny on `specs/*/00-informal.md` and edit denies on `specs/*/20-acceptance/**`, `scripts/check-*.sh`, `runs.jsonl`, and `specs/*/45-decisions.md`.

## AC-049-22 — `agents/spec-builder.md` reflects the 2-agent pipeline within the line cap
Given `agents/spec-builder.md`
When inspected and checked by `scripts/check-agent-line-cap.sh`
Then `agents/spec-builder.md` has at most 120 lines and `scripts/check-agent-line-cap.sh` exits 0
And `agents/spec-builder.md` contains no references to `spec-verifier`, `25-verification.md`, or `spec-pr-opener`.

# 25-verification.md — Specs 046/047

Verdict: PASS

## Evidence: scenario traceability

command: bash scripts/check-scenario-traceability.sh
exit: 0
at: 2026-12-13T18:29:12Z

Scenario traceability check: every scenario traced, every reference resolves.
Spec folders in scope at run time: 046-one-agent-per-task, 047-retire-extra-pipeline-agents.

## Evidence: full test suite

command: bash scripts/run-bats-parallel.sh scripts/tests/*.bats
exit: 0
at: 2026-12-13T18:29:12Z

SUMMARY: 1153 ok, 0 not ok (TAP 1..1153).
full log: /tmp/opencode/final-bats.log (outside the spec folder, by contract).

## Evidence: complexity gate

command: bash scripts/check-code-principles.sh --gates complexity --json
exit: 0
at: 2026-12-13T18:29:12Z

{"tier":"mvp","fails":0,"warns":3}
Warnings are pre-existing Go template findings, not on the changed surface.

## Evidence: design-principles gate

command: bash scripts/check-code-principles.sh
exit: 0
at: 2026-12-13T18:29:12Z

Design-principles check: 0 FAIL(s), 72 WARN(s). WARNs are review hints.

## Evidence: scenario-to-behavior spot check

command: grep -n -A10 'AC-047-07' scripts/tests/ac-047-agent-retirement.bats; grep -n -A8 'AC-047-42' scripts/tests/ac-047-loadability.bats
exit: 0
at: 2026-12-13T18:29:12Z

Spot check passed: AC-047-07 asserts the five retired agent files are absent and
the surviving surface is exactly spec-specifier, spec-builder, spec-verifier,
spec-pr-opener; AC-047-42 asserts the four OpenCode definitions carry a file
prompt reference, no tools list, and the pinned-runtime probe plus the
tools-list-only negative fixture. Assertions match the scenario text.

## Finding: no unaccounted behavior

The diff is the cast shrink, scripted evidence, dispatcher, docs, and loadability
work the spec describes. No production behavior outside the spec is introduced.

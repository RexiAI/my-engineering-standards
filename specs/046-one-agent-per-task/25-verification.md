# 25-verification.md — Specs 046/047

Verdict: PASS

## Evidence: scenario traceability

command: bash scripts/check-scenario-traceability.sh
exit: 0
at: 2026-12-13T18:26:56Z

Scenario traceability check: every scenario traced, every reference resolves.
Spec folders in scope: 046-one-agent-per-task, 047-retire-extra-pipeline-agents.

## Evidence: full test suite

command: bash scripts/run-bats-parallel.sh scripts/tests/*.bats
exit: 0
at: 2026-12-13T18:26:56Z

SUMMARY: 1153 ok, 0 not ok (TAP 1..1153).
full log: /tmp/opencode/final-bats.log (outside the spec folder, by contract).

## Evidence: complexity gate

command: bash scripts/check-code-principles.sh --gates complexity --json
exit: 0
at: 2026-12-13T18:26:56Z

{"tier":"mvp","fails":0,"warns":3}
The three warnings are pre-existing Go template findings (KISS_LINES), not in the
changed surface. Blocking gate passes.

## Evidence: design-principles gate

command: bash scripts/check-code-principles.sh
exit: 0
at: 2026-12-13T18:26:56Z

Design-principles check: 0 FAIL(s), 72 WARN(s).
WARNs are review hints; no FAIL blocks the pipeline.

## Evidence: scenario-to-behavior spot check

command: grep -n -A8 'AC-046-12' scripts/tests/resolve-pipeline-mode.bats; grep -n -A8 'AC-047-42' scripts/tests/ac-047-loadability.bats
exit: 0
at: 2026-12-13T18:26:56Z

Spot check passed: AC-046-12 asserts profile=split, implements=2 and
strength=verified for standard/standard, and frontier=single across tiers in
resolve-pipeline-mode.bats; AC-047-42 asserts the four config definitions carry
{a file prompt reference} and no tools list, and that the pinned-runtime probe
prints PASS for the four agents plus the tools-list-only negative fixture.
Assertions match the Given/When/Then text, not merely the test name.

## Finding: no unaccounted behavior

Diff skims as the cast/decision change the spec describes: ADR 0031/0032,
capability config, resolver, risk detector, builder, five agent retirements,
scripted evidence, dispatcher, docs, loadability. No production behavior outside
the spec is introduced.

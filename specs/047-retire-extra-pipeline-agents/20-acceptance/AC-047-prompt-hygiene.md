# AC-047: Prompts carry goals and gates, not boosters and rituals

## AC-047-29 — Build-time prompts carry no booster tokens
Given `agents/spec-builder.md`, `agents/spec-verifier.md`, `commands/build.md`,
and `.agents/skills/build/SKILL.md`
When each is matched against `\b(IMPORTANT|CRITICAL|MUST|ALWAYS|REQUIRED|YOU MUST|UNDER NO CIRCUMSTANCES)\b`
Then no match is found in any of the four files

## AC-047-30 — Every prompt states goal, reasons, completion criteria, and gates
Given each of the four build-time prompt files
Then it carries a `Goal` heading
And it carries a `Why` heading
And it carries a `Completion criteria` heading
And it carries a `Gates` heading
And the goal appears before the procedure

## AC-047-31 — Gate ids are listed, gate execution is not duplicated
Given each `Gates` section
Then it names gate ids and script paths
And it contains no direct invocation matching `bash scripts/check-` or
`./scripts/check-`
And it names `scripts/record-gate-run.sh` as the evidence path
And no prompt re-runs a gate the builder already recorded

## AC-047-32 — Remediation is bounded, never "until green"
Given the four build-time prompt files
Then no file contains `re-run until green`, `run until it passes`, or
`until green`
And each names the max-3 remediation budget
And each routes a repeated failure to an escalation or a stop, not an unbounded
loop

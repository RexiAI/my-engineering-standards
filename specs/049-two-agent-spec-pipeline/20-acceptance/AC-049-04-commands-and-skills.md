# AC-049-04: Simplify `/spec`, `/build`, and `/autopilot` commands and skills

## AC-049-17 — `/spec` command and skill invoke `spec-specifier` directly
Given `commands/spec.md` and `.agents/skills/spec/SKILL.md`
When both files are inspected
Then `commands/spec.md` does not set `agent: spec-pipeline`
And both files run `scripts/judgment-preflight.sh` and `scripts/autopilot-trigger.sh`, resolve or create `00-informal.md`, invoke `spec-specifier` directly, and stop at the human review gate in normal mode
And neither file references `spec-pipeline`, `spec-verifier`, or `spec-pr-opener`.

## AC-049-18 — `/build` and `/autopilot` commands and skills delegate to `scripts/run-spec-build.sh`
Given `commands/build.md`, `.agents/skills/build/SKILL.md`, `commands/autopilot.md`, and `.agents/skills/autopilot/SKILL.md`
When all four files are inspected
Then none of them reference `spec-pipeline`, `spec-verifier`, `spec-pr-opener`, or `scripts/resolve-pipeline-mode.sh`
And they route build execution through `scripts/run-spec-build.sh` (with `spec-builder` as the sole build agent).

## AC-049-19 — `/autopilot` preserves empty-args usage and queue halt contract
Given `commands/autopilot.md` and `.agents/skills/autopilot/SKILL.md`
When both files are inspected
Then both specify the exact empty-arguments output `usage: /autopilot <slug> [<slug> ...]`
And both specify `scripts/autopilot-preflight.sh`, `scripts/autopilot-decisions.sh`, `scripts/autopilot-report.sh`, and halting the queue at the first hard stop.

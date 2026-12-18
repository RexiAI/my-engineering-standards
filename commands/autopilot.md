---
description: Run one or more specs end to end in autopilot mode — no human review gate, every ask resolved per the documented disposition and recorded.
---

Run the spec pipeline in autopilot mode (`docs/SPEC_PIPELINE.md §Autopilot mode`)
for every slug in `$ARGUMENTS`, in the order given.
Treat each slug as its own autopilot run:
`/autopilot 001-x 002-y` runs `001-x` to completion (or to its first hard stop),
then `002-y`.

If `$ARGUMENTS` is empty, print exactly:

    usage: /autopilot <slug> [<slug> ...]

and stop. Do not guess or infer a slug from the working tree.

Autopilot is explicitly on for this command, regardless of any token or
`SPEC_AUTOPILOT` value: never ask the user anything, never wait for human input,
and never stop for the human review gate between Specifier and Builder. Resolve
every ask per the `## Autopilot mode` disposition table and record the decision in
`specs/NNN-slug/45-decisions.md` (`scripts/autopilot-decisions.sh`).

1. Before each queue item run `scripts/autopilot-preflight.sh <slug>`; on a non-zero
   exit stop the queue immediately without skipping to the next slug.
2. Delegate build execution to `scripts/run-spec-build.sh --autopilot $ARGUMENTS`
   (which runs `spec-specifier` when `10-tasks.md` is missing and `00-informal.md`
   exists, runs `spec-builder` and all deterministic gates, and invokes
   `scripts/open-spec-pr.sh` for stage 5b, repush, and stage 5d).
3. At the first hard stop write the morning report with `scripts/autopilot-report.sh`,
   then stop the queue — do not skip to the next slug.
4. On an environment or tool problem (missing file, broken credential), call
   `scripts/record-harness-issue.sh specs/<slug> --kind <environment|task|tool>
   --task <label> --detail <text>` and then continue or stop per the existing
   matrix. A harness issue is not a gate failure, and it is never a pass.

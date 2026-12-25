# AC-057: /spec autopilot delegates to the driver

## AC-057-11 — Autopilot path hands stages 2–5d to the driver
Given `commands/spec.md`
When its autopilot section is read
Then it names `scripts/run-spec-build.sh` as the runner for stages 2–5d
And it does not instruct running stages 2–5d inline

## AC-057-12 — Final line names --resume when archive missing
Given `commands/spec.md`
When its autopilot section is read
Then it requires the final line to name `scripts/run-spec-build.sh --resume <slug>` whenever `docs/changes/<slug>.md` does not exist

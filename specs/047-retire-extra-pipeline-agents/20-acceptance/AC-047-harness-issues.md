# AC-047: Unattended runs record harness problems deterministically

## AC-047-33 — An issue appends one complete block
Given `specs/NNN-slug/` exists
When `scripts/record-harness-issue.sh specs/NNN-slug --kind tool --task "build" --detail "gh missing"` runs
Then it exits 0
And `specs/NNN-slug/35-harness-issues.md` is created if absent
And it gains one block carrying `Kind:`, `Task:`, `At:`, and `Detail:`
And `At:` matches `YYYY-MM-DDTHH:MM:SSZ`
And a second invocation appends a second block without rewriting the first
Given a `--detail` carrying a token value, a `*_KEY=` assignment, or a URL with
embedded credentials
Then the written `Detail:` line carries a redacted marker instead of the value
And the raw secret never reaches the file

## AC-047-34 — A gate failure is not a harness issue
Given the same spec folder
When the script runs with `--kind gate`
Then it exits 1
And it writes nothing to `35-harness-issues.md`
And stderr states that gate failures are reported by the gate
Given a `--detail` that matches a secret pattern
Then the block carries a redacted marker in `Detail:`
And the matched value is never stored raw

## AC-047-35 — Invalid targets are refused
Given a spec directory that does not exist
When the script runs
Then it exits 2
And it creates no file
Given a slug containing `/` or `..`
Then it exits 2
And it writes nothing outside `specs/`

## AC-047-36 — The morning report links the evidence and both surfaces wire it
Given a manifest whose spec has `35-harness-issues.md`
When `scripts/autopilot-report.sh --manifest <file>` runs
Then that spec's status block carries `Harness issues: specs/NNN-slug/35-harness-issues.md`
Given a manifest whose spec has no such file
Then its status block carries no `Harness issues:` line
Given `commands/autopilot.md` and `.agents/skills/autopilot/SKILL.md`
Then both name `scripts/record-harness-issue.sh`
And neither describes a harness issue as a gate failure or a pass

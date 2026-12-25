# AC-057: archive-spec.sh strips ANSI escapes

## AC-057-06 — Colour codes are removed, text kept
Given spec artifacts whose `30-report.md` contains `ESC[0;32mPASSESC[0m`
When `scripts/archive-spec.sh` archives the spec
Then `docs/changes/<slug>.md` contains no 0x1B byte
And it contains the text `PASS`

## AC-057-07 — Clean input is unchanged
Given spec artifacts that contain no 0x1B byte
When `scripts/archive-spec.sh` archives the spec
Then `docs/changes/<slug>.md` is byte-identical to the output produced without the filter

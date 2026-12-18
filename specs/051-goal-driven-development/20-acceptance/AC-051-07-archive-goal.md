# AC-051-07: Archive goal evidence into the long-lived change record

## AC-051-23 — Archive preserves the goal contract and attempt summary
Given a finished spec folder with `12-goal.md` and two files in `50-attempts/`
When `scripts/archive-spec.sh` runs
Then `docs/changes/NNN-slug.md` contains the goal contract content
And it contains a `## Goal attempts` section listing each attempt in order with
its strategy, metric before/after, and decision (`kept`/`discarded`)
And the spec folder is removed
Given a finished spec folder without `12-goal.md`
When `scripts/archive-spec.sh` runs
Then the archive contains no goal contract or `## Goal attempts` section

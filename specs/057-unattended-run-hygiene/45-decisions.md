# 057 — Autopilot decisions

## D1 — Name of the ESC-byte check
Condition: Acceptance criteria ambiguous — informal spec requires "a check" but names no script.
Options: new `scripts/check-no-escape-bytes.sh`; extend `scripts/check-specs-archived.sh`.
Chosen: new `scripts/check-no-escape-bytes.sh`, wired into self-ci.
Why: Single-purpose gate, isolated and easy to remove; does not change an existing gate's semantics.
Reversibility: Delete the script and its self-ci line.
At: 2026-12-25T00:00:00Z

## D2 — Exact read-only allow patterns
Condition: Acceptance criteria ambiguous — pattern syntax for the allowed commands unspecified.
Options: broad `sed *`; restricted `sed -n *`; per-command globs with trailing ` *`.
Chosen: `cat *`, `ls *`, `wc *`, `grep *`, `rg *`, `head *`, `sed -n *`, `git log*`, `git diff*`, `git show*`; catch-all stays `ask`.
Why: Most conservative — excludes `sed -i`; nothing beyond the informal list is allowed.
Reversibility: Edit frontmatter keys.
At: 2026-12-25T00:00:00Z

## D3 — ESC check scope
Condition: Acceptance criteria ambiguous — "tracked file" scope and stripping extent.
Options: all files on disk; `git ls-files` under `docs/changes/` and `specs/`.
Chosen: `git ls-files` under those two paths only; archive filter strips CSI sequences then any lone ESC byte.
Why: Matches informal text literally; avoids failing on local untracked scratch files.
Reversibility: Change the path list in the script.
At: 2026-12-25T00:00:00Z

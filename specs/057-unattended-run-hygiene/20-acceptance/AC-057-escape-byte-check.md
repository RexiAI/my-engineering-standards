# AC-057: ESC-byte check

## AC-057-08 — Tracked file with ESC byte fails
Given a fixture git repo with a tracked `docs/changes/x.md` containing a 0x1B byte
When `scripts/check-no-escape-bytes.sh <fixture>` runs
Then the exit status is 1
And stdout or stderr names `docs/changes/x.md`

## AC-057-09 — Clean tracked files pass
Given a fixture git repo whose tracked files under `docs/changes/` and `specs/` contain no 0x1B byte
When `scripts/check-no-escape-bytes.sh <fixture>` runs
Then the exit status is 0

## AC-057-10 — Untracked and out-of-scope files are ignored
Given a fixture git repo with clean tracked files
And an untracked `specs/y.md` containing a 0x1B byte
And a tracked `scripts/z.sh` containing a 0x1B byte
When `scripts/check-no-escape-bytes.sh <fixture>` runs
Then the exit status is 0

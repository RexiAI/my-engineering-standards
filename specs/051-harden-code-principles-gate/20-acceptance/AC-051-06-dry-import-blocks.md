# AC-051-06: DRY import-block exemption

## AC-051-20 — Identical consecutive import blocks do not trigger DRY duplication
Given a directory containing two non-test Java files sharing 5 identical consecutive `import ...;` lines and different class bodies
When `scripts/check-code-principles.sh --gates dry` runs on that directory
Then no `Possible duplication` finding is emitted
And the command exits with status 0

## AC-051-21 — Genuine four-line code duplicate still warns
Given a directory containing two non-test Java files with an identical 4-line method body block
When `scripts/check-code-principles.sh --gates dry` runs on that directory
Then `Possible duplication` is emitted as `WARN`
And the command exits with status 0

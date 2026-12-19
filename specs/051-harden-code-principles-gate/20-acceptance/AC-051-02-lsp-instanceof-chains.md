# AC-051-02: LSP excessive instanceof chains

## AC-051-07 — Java file with three or more instanceof checks fails
Given a directory containing a non-test Java file with 3 `instanceof` checks
When `scripts/check-code-principles.sh --gates solid` runs on that directory
Then an `LSP:` finding is emitted as `FAIL`
And the command exits with status 1

## AC-051-08 — Java file with two instanceof checks passes
Given a directory containing a non-test Java file with 2 `instanceof` checks
When `scripts/check-code-principles.sh --gates solid` runs on that directory
Then no `LSP:` finding is emitted
And the command exits with status 0

## AC-051-09 — Python isinstance chains stay WARN
Given a directory containing a non-test Python file with 3 `isinstance(` checks and under 150 lines
When `scripts/check-code-principles.sh --gates solid` runs on that directory
Then the `LSP:` finding is emitted as `WARN` and not `FAIL`
And the command exits with status 0

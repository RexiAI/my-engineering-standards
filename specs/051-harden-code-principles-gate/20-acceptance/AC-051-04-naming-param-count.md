# AC-051-04: Naming parameter count check

## AC-051-14 — Function or method with more than three parameters fails
Given a directory containing a non-test Java file with a method declaring 4 parameters
When `scripts/check-code-principles.sh --gates naming` runs on that directory
Then `Naming: more than three parameters` is emitted as `FAIL`
And the command exits with status 1

## AC-051-15 — Function or method with three parameters passes
Given a directory containing a non-test Java file with a method declaring 3 parameters and no other naming violations
When `scripts/check-code-principles.sh --gates naming` runs on that directory
Then no `Naming: more than three parameters` finding is emitted
And the command exits with status 0

## AC-051-16 — Other naming heuristics remain WARN and shell files remain excluded
Given a directory containing a non-test Java file with a single-character identifier `int x = 1;` and a shell script `vars.sh` with `x=1`
When `scripts/check-code-principles.sh --gates naming --blocking naming` runs with `STRICT_CLEAN_CODE=1`
Then `Naming: single-character identifier` is emitted as `WARN` and not `FAIL`
And `vars.sh` is not reported
And the command exits with status 0

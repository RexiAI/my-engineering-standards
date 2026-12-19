# AC-051-03: KISS method length and parameter count

## AC-051-10 — Method body over 20 lines fails
Given a directory containing a non-test Java file with a method whose body exceeds 20 lines and has cyclomatic complexity 1
When `scripts/check-code-principles.sh --gates complexity` runs on that directory
Then `Method body >20 lines` is emitted as `FAIL`
And the command exits with status 1

## AC-051-11 — Method with more than 6 parameters fails
Given a directory containing a non-test Java file with a method declaring 7 parameters
When `scripts/check-code-principles.sh --gates complexity` runs on that directory
Then `Method with >6 parameters` is emitted as `FAIL`
And the command exits with status 1

## AC-051-12 — Boundary method length and parameter count pass
Given a directory containing a non-test Java file with a method having a body of 18 lines and 6 parameters and cyclomatic complexity 1
When `scripts/check-code-principles.sh --gates complexity` runs on that directory
Then neither `Method body >20 lines` nor `Method with >6 parameters` is emitted
And the command exits with status 0

## AC-051-13 — Python KISS findings stay WARN during ADR 0006 warn phase
Given a directory containing a non-test Python file with a function exceeding 20 lines and under 150 total file lines
When `scripts/check-code-principles.sh --gates complexity` runs on that directory
Then `Method body >20 lines (python)` is emitted as `WARN` and not `FAIL`
And the command exits with status 0

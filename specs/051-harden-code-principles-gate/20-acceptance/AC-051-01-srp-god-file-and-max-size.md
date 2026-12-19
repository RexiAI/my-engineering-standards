# AC-051-01: SRP god files and multi-language max file size

## AC-051-01 — Java and JS/TS files over 150 lines fail the gate
Given a directory containing a non-test Java file with 151 lines
And a non-test TypeScript file with 151 lines
When `scripts/check-code-principles.sh --gates solid` runs on that directory
Then both files are reported as `FAIL`
And the command exits with status 1

## AC-051-02 — God file with more than 15 methods fails the gate
Given a directory containing a non-test Java file with 16 methods and fewer than 150 lines
When `scripts/check-code-principles.sh --gates solid` runs on that directory without `STRICT_GOD_FILE` set
Then the file is reported as `FAIL` for SRP god file
And the command exits with status 1

## AC-051-03 — Python file over 150 lines fails the max file-size check
Given a directory containing a non-test Python file with 151 lines
When `scripts/check-code-principles.sh --gates solid` runs on that directory
Then the Python file is reported as `FAIL`
And the command exits with status 1

## AC-051-04 — CSS file over 200 lines fails the max file-size check
Given a directory containing only a CSS file (`styles.css`) with 201 lines
When `scripts/check-code-principles.sh --gates solid` runs on that directory
Then the CSS file is analyzed rather than skipped as empty
And it is reported as `FAIL`
And the command exits with status 1

## AC-051-05 — Boundary sizes pass without SRP findings
Given a directory containing a 150-line Java file with 15 methods
And a 150-line TypeScript file
And a 150-line Python file
And a 200-line CSS file
When `scripts/check-code-principles.sh --gates solid` runs on that directory
Then no SRP god-file or max-file-size finding is emitted
And the command exits with status 0

## AC-051-06 — Unrelated SOLID checks remain WARN
Given a directory with a 4-case switch (OCP), a 7-method interface (ISP), and a domain-to-repository import (DIP), each in files under 150 lines
When `scripts/check-code-principles.sh --gates solid` runs on that directory
Then OCP, ISP, and DIP findings are emitted as `WARN` and not `FAIL`
And the command exits with status 0

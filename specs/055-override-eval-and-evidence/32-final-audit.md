## Incomplete
- None outstanding; all 17 scenarios have tests.

## Assumed without checking
- Child repos have python3 on PATH (used by pkg_has_script to read package.json); python3 is already required by the Python stack rule.
- Real `opencode` agent invocations unchanged (only SPEC_*_CMD paths touched).

## Not exercised
- Live /build run end to end against a real child repo.
- AC-055-16 is traced by a retention test; the real proof is the whole-suite bats exit 0 recorded in 25-verification.md.

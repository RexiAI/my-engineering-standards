# AC-059-03: Repository validation gates

## AC-059-06 — Orchestration and Antigravity gates pass
Given the vendored skill and updated docs
When running `scripts/check-orchestration.sh` and `scripts/check-antigravity.sh`
Then both scripts exit 0

## AC-059-07 — Full validation target passes
Given the vendored skill and updated docs
When running `make validate-all`
Then the command exits 0

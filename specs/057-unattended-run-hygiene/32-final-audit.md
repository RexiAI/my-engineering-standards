# 057 — Final audit

## Incomplete

- Mutation evidence (`## Mutation testing`) is appended by `scripts/run-mutation.sh`, not written by the builder.
- Gate runs not yet recorded through `scripts/record-gate-run.sh` / audit-trail evidence blocks (see `30-report.md`).

## Assumed without checking

- Opencode permission evaluation is last-match-wins: `"*": ask` is placed first in `permission.bash` so the specific `allow`/`deny` entries take effect. Not verified against a live opencode run.
- `sed -n *` still permits `sed -n 'w file'`; accepted per spec D2.

## Not exercised

- A real (non-stubbed) `opencode` stage-1 run through the driver.
- `.github/workflows/self-ci.yml` step was added but not run in GitHub Actions.

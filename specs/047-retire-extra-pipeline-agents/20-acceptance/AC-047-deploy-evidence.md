# AC-047: Deploy verification is a script with the same evidence

## AC-047-16 — A healthy lane writes a PASS artifact
Given a frontend lane with a reachable deploy URL
And the health endpoint returns HTTP 200
And the E2E verdict is pass
When `scripts/verify-production-deploy.sh specs/NNN-slug` runs
Then it exits 0
And `specs/NNN-slug/40-deploy.md` carries `Deploy URL:`, `Build status:`,
`Health check:`, `E2E:`, and `Verdict: PASS`

## AC-047-17 — A failing check can never produce a PASS
Given the health endpoint returns HTTP 500
When the script runs
Then it exits 1
And `40-deploy.md` carries `Verdict: FAIL`
And it does not carry `Verdict: PASS`
Given the health endpoint is healthy but the E2E verdict is fail
Then it exits 1
And the artifact carries `Verdict: FAIL`

## AC-047-18 — A non-frontend lane records a reasoned skip
Given a lane with no frontend surface
When the script runs
Then it exits 0
And `40-deploy.md` carries `Verdict: SKIP`
And it carries a non-empty `Reason:` line

## AC-047-19 — The script never deploys and no deploy agent remains
Given `scripts/verify-production-deploy.sh`
Then it contains no `vercel deploy`, `vercel --prod`, or equivalent deploy
command
And it does not create a deployment
Given `agents/` and `commands/`
Then neither names `spec-deployer`
And the dispatcher calls `scripts/verify-production-deploy.sh` directly

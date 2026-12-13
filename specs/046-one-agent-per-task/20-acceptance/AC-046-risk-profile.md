# AC-046: High risk adds gates and human review, never agents

## AC-046-21 — A declared high-risk spec keeps one agent and adds the risk gates
Given `10-tasks.md` contains the exact line `Risk: high`
And an `mvp` fixture with `SPEC_IMPLEMENTER_CLASS=frontier` and
`SPEC_VERIFIER_CLASS=frontier`
When `scripts/detect-risk-profile.sh <fixture-spec-dir>` runs
Then it prints `risk=high` and a `reason=` line
When the resolver runs on the same spec
Then stdout carries `profile=single`, `implements=1`, and
`human_review=required`
And it carries `required_gates=check-no-hardcoded-secrets.sh,check-code-principles.sh,check-scenario-traceability.sh,run-mutation.sh`
And `implements` is unchanged from the frontier profile

## AC-046-22 — High risk on a split class still uses two agents
Given `10-tasks.md` contains `Risk: high`
And `SPEC_IMPLEMENTER_CLASS=standard` and `SPEC_VERIFIER_CLASS=standard`
When the resolver runs
Then stdout carries `profile=split`, `implements=2`, and
`human_review=required`
And no output field names a third agent or a second verifier

## AC-046-23 — Risk is detected from declared paths and from the real diff
Given `10-tasks.md` names `src/auth/session.ts`
And `config/risk-paths.txt` contains `**/auth*`
When the detector runs on the spec folder
Then it prints `risk=high`
And its `reason=` line names the matched path
Given a spec that names `src/main/java/com/acme/AuthService.java`
Then the detector prints `risk=high` from `**/*Auth*`
Given a spec that names `internal/authz.go`
Then the detector prints `risk=high` from `**/auth*`
Given a spec that names `db/migrations/0007_orders.sql`
Then the detector prints `risk=high` from `**/migrations/**`
Given `10-tasks.md` names only `docs/README.md` and `scripts/x.sh`
Then it prints `risk=standard`
Given a git worktree whose `git diff --name-only <base>...HEAD` lists
`internal/payments/charge.go`
When the detector runs with `--diff <base>`
Then it prints `risk=high` and `reason=diff:internal/payments/charge.go`
And it never reads `10-tasks.md` in `--diff` mode
Given `--diff <base>` where the diff touches no pattern-matching path
Then it prints `risk=standard`

## AC-046-24 — Missing input is an error, never a low-risk guess
Given `10-tasks.md` does not exist in the spec folder
When `scripts/detect-risk-profile.sh <spec-dir>` runs
Then it exits 2
And it prints no `risk=` line
And stderr names the missing file
Given a `--diff` base ref that does not resolve
When the detector runs with `--diff <bad-ref>`
Then it exits 2
And it prints no `risk=` line

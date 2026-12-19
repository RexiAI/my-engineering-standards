# CI/CD Standards

## Trunk-Based Development Flow

The CI pipeline adapts to the trigger. Each stage is independently executable.

| Trigger | Jobs | Purpose |
|---------|------|---------|
| Push to feature branch | `unit-test` → `lint` | Fast feedback, <5 min |
| Pull request | `unit-test` → `lint` → `contract-test` → `integration-test` | Quality gate before merge |
| Merge to `main` | All of above + `deploy` → `docker` | Ship it |
| Weekly schedule | `smoke-test` → `contract-verification` → `e2e` | Full E2E on staging |

## Language Support

### Go (Makefile-based)

| Step | Make Target | When |
|------|-------------|------|
| `unit-test` | `make test` | Every push |
| `lint` | `make lint` | Every push |
| `contract-test` | `make test-contract` | PR only (Pact) |
| `integration-test` | `make test-integration` | PR only |
| `deploy` | `make build` | Merge to main |
| `docker` | `make docker` | Merge to main |

### Java (Maven)

| Step | Command | When |
|------|---------|------|
| `unit-test` | `mvn test -B` | Every push |
| `lint` | `mvn spotless:check` | Every push |
| `contract-test` | `mvn pact:verify` | PR only (Pact) |
| `integration-test` | `mvn verify -B -DskipITs=false` | PR only |
| `sonar` | `mvn sonar:sonar` | Optional, PR only |
| `deploy` | `mvn clean deploy -DskipTests` | Merge to main |
| `docker` | Docker build & push to GHCR | Merge to main |

Checkstyle config exists at `language-specific/java/checkstyle.xml` but is optional/manual — it is not a CI-enforced gate. Spotless (`spotless:check`) is the enforced Java formatter/lint check. See docs/TESTING.md §Static Analysis for the full tool table.

### Node.js (NestJS — backend)

| Step | Command | When |
|------|---------|------|
| `unit-test` | `npm test -- --passWithNoTests` | Every push |
| `lint` | `npm run lint && npm run format:check` | Every push |
| `contract-test` | `npm run test:pact` | PR only (Pact) |
| `integration-test` | `npm run test:integration` | PR only |
| `deploy` | `npm publish` | Merge to main |
| `docker` | Docker build & push to GHCR | Merge to main |

### React Native (Expo)

Mobile apps get the same per-push loop as the other frontends, with two divergences: there is no Docker image step by default (EAS builds remotely in Expo's cloud), and E2E is emulator-dependent so it is scheduled/optional rather than a per-push gate.

| Step | Command | When |
|------|---------|------|
| `unit-test` | `npm test -- --passWithNoTests` | Every push |
| `lint` | `npm run lint && npm run format:check` | Every push |
| `typecheck` | `npx tsc --noEmit` | Every push |
| `build/export` | `npx expo export` | Every push |
| `eas-build` | `npx eas-cli build --non-interactive` | Merge to main — requires EXPO_TOKEN |
| `eas-submit` | EAS Submit | Release path (store credentials) |
| `e2e (Maestro)` | `maestro test .maestro/` | Optional / scheduled — documented hook |

No Docker image step by default: EAS builds remotely, so there is nothing to push to a container registry on the happy path. Maestro E2E is emulator-dependent (it drives the real binary on a simulator or device), so it is a scheduled/optional job, not a per-push gate; v1 ships a documented hook — `.maestro/` flows run with `maestro test .maestro/` — rather than an active job in the workflow. See docs/TESTING.md and `language-specific/react-native/TESTING.md` for the RNTL vs Maestro split.

EAS jobs run only when `EXPO_TOKEN` is present, so a repo without an Expo account still gets green unit/lint/typecheck (and a real export bundle check). The EAS project id is committed config in `eas.json`/`app.json`, not a CI secret.

## Architecture

### Composable Parent-Child Model

The standards repo provides orthogonal backend, frontend, and shared reusable workflows. Child repos compose them with multiple `uses:` jobs in a single `ci.yml`:

```
my-engineering-standards/                    ← Parent (this repo)
├── .github/workflows/
│   ├── backend/
│   │   ├── ci-java.yml                     ← Reusable: Java (mvn)
│   │   ├── ci-go.yml                       ← Reusable: Go (make)
│   │   └── ci-node.yml                     ← Reusable: Node.js backend (npm)
│   ├── frontend/
│   │   ├── ci-nextjs.yml                   ← Reusable: Next.js
│   │   ├── ci-react.yml                    ← Reusable: React (Vite)
│   │   ├── ci-react-native.yml             ← Reusable: React Native (Expo)
│   │   ├── ci-angular.yml                  ← Reusable: Angular
│   │   └── ci-static.yml                   ← Reusable: static HTML
│   └── shared/
│       ├── ci-dependabot.yml               ← Auto-merge patches
│       ├── ci-e2e-weekly.yml               ← Weekly E2E smoke tests
│       ├── ci-release.yml                  ← Semantic Release
│       ├── ci-contract.yml                 ← Pact contract tests
│       ├── ci-security.yml                 ← SAST/SCA scans
│       ├── ci-e2e.yml                      ← Full E2E pipeline
│       └── pr-review.yml                   ← PR review agent (comment-only)
├── ci/
│   ├── parent.yml                          ← Shared variables reference
│   ├── gitlab/                             ← GitLab CI templates
│   │   ├── gitlab-ci.yml                   ← Parent GitLab template
│   │   ├── backend/
│   │   │   ├── ci-java.yml
│   │   │   ├── ci-go.yml
│   │   │   └── ci-node.yml
│   │   └── shared/
│   │       ├── ci-dependabot.yml
│   │       ├── ci-e2e-weekly.yml
│   │       └── ci-release.yml
│   ├── templates/                          ← Templates for generation
│   │   ├── Makefile.go
│   │   ├── child-ci-*.yml
│   │   ├── pact-*.yml
│   │   ├── dependabot.yml
│   │   └── releaserc.json
├── scripts/
│   ├── bootstrap.sh                        ← Full project init
│   └── init-ci.sh                          ← CI/CD generator
└── docs/
    └── CI_CD.md

your-project/                                ← Child repo (e.g. monorepo with api + web)
├── .github/workflows/ci.yml                ← Generated: composes backend + frontend jobs
├── .github/dependabot.yml                  ← Generated
├── .releaserc.json                         ← Generated (Node/frontend; also Java/Go-only with --with-release)
├── Makefile                                ← Generated (Go only)
└── .standards/                             ← Git submodule
```

### GitHub Actions: Child composes Parent

The child's `ci.yml` calls orthogonal reusable workflows — one per layer:

```yaml
# Caller-side permission cap — the union of everything the callees below
# declare (write implies read). A callee requesting more than this block
# allows fails the ENTIRE run at startup. See §Reusable-workflow permissions
# below and docs/SECURITY.md §CI/CD Supply Chain.
permissions:
  contents: write      # ci-release.yml (tags / releases)
  packages: write      # ci-*.yml docker push to GHCR
  issues: write        # ci-release.yml
  pull-requests: write # ci-release.yml / ci-pr-review.yml

jobs:
  # ── Backend CI ──
  backend-ci:
    uses: RexiAI/my-engineering-standards/.github/workflows/ci-go.yml@<commit-sha>  # pinned — see docs/SECURITY.md §CI/CD Supply Chain
    with:
      go-version-file: go.mod
      docker-registry: ghcr.io
    secrets:
      GHCR_TOKEN: ${{ secrets.GHCR_TOKEN }}

  # ── Frontend CI ──
  frontend-ci:
    uses: RexiAI/my-engineering-standards/.github/workflows/ci-nextjs.yml@<commit-sha>  # pinned — see docs/SECURITY.md §CI/CD Supply Chain
    with:
      node-version-file: .nvmrc
    secrets:
      GHCR_TOKEN: ${{ secrets.GHCR_TOKEN }}

  # ── Shared: Release (runs on main merge) ──
  release:
    needs: [backend-ci, frontend-ci]
    if: github.ref_name == github.event.repository.default_branch
    uses: RexiAI/my-engineering-standards/.github/workflows/ci-release.yml@<commit-sha>  # pinned — see docs/SECURITY.md §CI/CD Supply Chain
    secrets:
      GH_TOKEN: ${{ secrets.GH_TOKEN }}

  # ── Shared: E2E (weekly schedule) ──
  e2e:
    if: github.event_name == 'schedule'
    uses: RexiAI/my-engineering-standards/.github/workflows/ci-e2e-weekly.yml@<commit-sha>  # pinned — see docs/SECURITY.md §CI/CD Supply Chain
    with:
      target-url: https://staging.example.com
```

### Reusable-workflow permissions (caller-side cap)

A called workflow's `permissions:` block is a *request*, capped by its caller:
the callee's `GITHUB_TOKEN` gets the callee's declaration intersected with the
caller's own `permissions:` block — and when the caller declares nothing, the
org/repo **default** token permissions apply. If a callee requests more than
the caller allows, GitHub fails the run **at startup**: no jobs, no logs, a
`startup_failure` conclusion whose one annotation reads:

```
Error calling workflow '…ci-nextjs.yml@<sha>'. The workflow is requesting
'packages: write', but is only allowed 'packages: read'.
```

Orgs commonly run a read-only default `GITHUB_TOKEN`, so a caller without an
explicit `permissions:` block is broken by default. Every caller `init-ci.sh`
generates therefore carries one, sized to the union of the callees it wires:

| Callees wired | Caller `permissions:` block |
|---|---|
| any `ci-<lang>` / `ci-<frontend>` (always) | `contents: read` + `packages: write` |
| `+ --with-release` | `contents: write`, `issues: write`, `pull-requests: write` |
| `+ --with-pr-review` | `pull-requests: write` |
| `ci-deploy-*` | covered (`packages: read` ⊆ `write`) |

Hand-writing a caller? Read each callee's top-level `permissions:` key and
grant the union — never rely on the org default.

## Toolchain Versions

**Never hardcode a language runtime version in more than one place.** The version manifest a language's own tooling already reads (`go.mod`, `.nvmrc`, `.java-version`, `.python-version`) is the single source of truth. CI, Dockerfiles, and reusable workflow inputs all resolve from it — none of them declare a version independently.

| Lang | Manifest | GitHub input | Setup action |
|---|---|---|---|
| Go | `go.mod` (`go` line, plus `toolchain` if pinning a specific patch) | `go-version-file: go.mod` | `actions/setup-go` reads it natively |
| Node | `.nvmrc` | `node-version-file: .nvmrc` | `actions/setup-node` reads it natively |
| Python | `.python-version` | `python-version-file: .python-version` | `actions/setup-python` reads it natively |
| Java | `.java-version` (plain text, e.g. `21`) | `java-version-file: .java-version` | `actions/setup-java` has **no** native version-file input — `ci-java.yml`'s `resolve-version` job reads the file itself and feeds the resolved value to every other job via job outputs |

 `ci-{go,node,java}.yml` and `ci-{nextjs,react,angular}.yml` all default their `<lang>-version` input to the value that was hardcoded before v1.5.0 (`"1.26"`/`"22"`/`"21"`) for consumers who haven't adopted a manifest file yet. If a consumer sets `<lang>-version-file`, that always takes priority. New consumers should always set the version-file input and skip `<lang>-version` entirely — see the composed `ci.yml` example above.

Dockerfile templates (`templates/Dockerfile.{go,node,next}`) take the same version as a `ARG GO_VERSION=1.26` / `ARG NODE_VERSION=22` build-time default, overridable with `--build-arg` from the same manifest (`--build-arg GO_VERSION=$(go list -m -f '{{.GoVersion}}')`, `--build-arg NODE_VERSION=$(cat .nvmrc)`).

`GOTOOLCHAIN=auto` (Go's own default since 1.21) means a Go 1.22 CI runner will silently download and run whatever version `go.mod`'s `go` or `toolchain` line declares — bumping the manifest is enough, no runner image change needed. `pyenv`/`nvm`/`asdf` behave the same way for their languages when their respective version-file is present.

**Reproducibility vs. freshness are separate problems.** Pin in the manifest for reproducibility — never `GOTOOLCHAIN=latest`, never `FROM golang:latest`, both make `git bisect` and rebuilds non-deterministic. `.github/workflows/ci-toolchain-bump.yml` handles freshness: a weekly reusable workflow that queries each ecosystem's official release feed (go.dev, nodejs.org, actions/python-versions), rewrites the manifest file if a newer version exists, and opens a PR so CI validates the bump before merge — the same pattern Dependabot uses for libraries, applied to the runtime itself. Wire it into a consumer with:

```yaml
# .github/workflows/toolchain-bump.yml
on:
  schedule:
    - cron: '0 6 * * 1'   # weekly, Monday 06:00 UTC
  workflow_dispatch: {}
permissions:
  contents: write       # rewrites the manifest file on a branch
  pull-requests: write  # opens the bump PR
jobs:
  bump:
    uses: RexiAI/my-engineering-standards/.github/workflows/ci-toolchain-bump.yml@<commit-sha>  # pinned — see docs/SECURITY.md §CI/CD Supply Chain
```

It skips any manifest that doesn't exist in the consumer repo — safe to add even if you only use one of Go/Node/Python.

### GitLab CI: Child includes Parent (composable)

```yaml
include:
  - local: .standards/ci/gitlab/gitlab-ci.yml
  - local: .standards/ci/gitlab/backend/ci-go.yml
  - local: .standards/ci/gitlab/frontend/ci-nextjs.yml
  - local: .standards/ci/gitlab/shared/ci-release.yml

# ── Backend jobs ──
unit-test:
  extends: .go-unit
  stage: test

lint:
  extends: .go-lint
  stage: lint

# ── Frontend jobs ──
frontend-lint:
  extends: .nextjs-lint
  stage: lint

frontend-build:
  extends: .nextjs-build
  stage: deploy
```

## Getting Started

### New Project

```bash
cd your-project

# 1. Add submodule
git submodule add git@github.com:RexiAI/my-engineering-standards.git .standards

# 2. Run bootstrap (detects language, copies configs, prompts for CI)
./.standards/scripts/bootstrap.sh

# 3. Branch, then commit — never straight to main
git checkout -b chore/add-engineering-standards
git add .
git commit -m "chore: add engineering standards submodule"

# 4. Push the branch with an explicit upstream
git push -u origin chore/add-engineering-standards

# 5. Open the pull request (all changes reach main via PR)
gh pr create --fill
```

### CI Only (already bootstrapped)

Interactive:

```bash
./.standards/scripts/init-ci.sh
```

Pre-filled (backend-only, e.g. Go API):

```bash
./.standards/scripts/init-ci.sh \
  --platform github \
  --backend go \
  --registry ghcr.io
```

Pre-filled (monorepo, e.g. Go API + Next.js frontend):

```bash
./.standards/scripts/init-ci.sh \
  --platform github \
  --backend go \
  --frontend nextjs \
  --registry ghcr.io
```

### Workflow paths: flat, top-level only

All reusable workflows live flat in `.github/workflows/` — no `backend/`, `frontend/`, or `shared/` subdirectories. GitHub does not support reusable workflows in subdirectories of `.github/workflows/`; a reusable workflow must be at the top level or the caller workflow fails to build with `invalid value workflow reference: workflows must be defined at the top level of the .github/workflows/ directory`, which prevents every job (including `release`) from running.

A consumer's `uses:` therefore always points at a flat path:

```yaml
uses: RexiAI/my-engineering-standards/.github/workflows/ci-go.yml@<commit-sha>  # pinned — see docs/SECURITY.md §CI/CD Supply Chain
uses: RexiAI/my-engineering-standards/.github/workflows/ci-release.yml@<commit-sha>  # pinned — see docs/SECURITY.md §CI/CD Supply Chain
```

If your `ci.yml` still references the old subdirectory paths (`backend/`, `frontend/`, `shared/`), update them to the flat equivalents:

| Old (subdir) Path | New (flat) Path |
|----------|----------|
| `workflows/backend/ci-java.yml` | `workflows/ci-java.yml` |
| `workflows/backend/ci-go.yml` | `workflows/ci-go.yml` |
| `workflows/backend/ci-node.yml` | `workflows/ci-node.yml` |
| `workflows/frontend/ci-{angular,nextjs,react,react-native,static}.yml` | `workflows/ci-{angular,nextjs,react,react-native,static}.yml` |
| `workflows/shared/ci-{contract,dependabot,deploy-*,e2e,e2e-weekly,release,security,toolchain-bump}.yml` | `workflows/ci-{contract,dependabot,deploy-*,e2e,e2e-weekly,release,security,toolchain-bump}.yml` |
| `workflows/shared/pr-review.yml` | `workflows/ci-pr-review.yml` |

Steps:
1. Update `uses:` paths in `.github/workflows/ci.yml` to the flat paths above (drop the `backend/`, `frontend/`, `shared/` prefix)
2. Regenerate with `init-ci.sh --platform github --backend node --frontend nextjs` (it now emits flat paths)
3. Split monolithic `ci-node.yml` into backend (NestJS) + frontend (Next.js/React) jobs if you have a monorepo

### Required Secrets

| Secret | Used By |
|--------|---------|
| `GHCR_TOKEN` | Docker image push (all languages) |
| `MAVEN_USERNAME` | GitHub Packages deploy (Java) |
| `MAVEN_PASSWORD` | GitHub Packages deploy (Java) |
| `NPM_TOKEN` | npm publish (Node.js) |
| `SONAR_TOKEN` | SonarQube analysis (optional) |
| `PACT_BROKER_URL` | Contract tests (optional) |
| `EXPO_TOKEN` | EAS build (React Native; merge-to-main path only) |
| `GH_TOKEN` | Semantic Release (release, opt-in only) |
| `DEEPSEEK_API_KEY` | API key for the PR review agent's default provider, DeepSeek official (opt-in via `init-ci.sh --with-pr-review` only) |
| `OPENCODE_API_KEY` | Optional: API key for a non-DeepSeek provider used with an explicit `PR_REVIEW_MODEL` override (opt-in only) |

## CI Job Orchestration — Parallel Feedback

All reusable frontend workflows (`ci-react.yml`, `ci-nextjs.yml`, etc.) run `unit-test`, `lint`, and `build` **in parallel with no `needs` between them**. Only `docker` has `needs: [build]`. This preserves full signal: a lint failure never causes Build to show SKIPPED and hide a real build breakage (the spec/001 anti-pattern: `build: needs: [lint, unit-test]`). If branch protection needs a single required check, add an aggregator job:

```yaml
ci-success:
  needs: [unit-test, lint, build]
  if: always()
  runs-on: ubuntu-latest
  steps:
    - run: |
        [[ "${{ needs.unit-test.result }}" == "success" ]] || exit 1
        [[ "${{ needs.lint.result }}" == "success" ]]      || exit 1
        [[ "${{ needs.build.result }}" == "success" ]]     || exit 1
```

Canonical reference: `.standards/.github/workflows/ci-react.yml` — comment above `build:` job states the parallel rule explicitly. See also `docs/CODING_CONVENTIONS.md §CI Job Orchestration — Clean Feedback`.

## Weekly E2E Pipeline

*Conformance tier: `production`. See docs/CONFORMANCE_TIERS.md — projects with no staging environment don't need this job; it has nothing to run against.*

Full end-to-end tests run **every Sunday at 2am UTC**.

Your project configures endpoints:

```yaml
# .github/workflows/e2e.yml
name: Weekly E2E
on:
  schedule:
    - cron: '0 2 * * 0'

permissions:
  contents: read

jobs:
  e2e:
    uses: RexiAI/my-engineering-standards/.github/workflows/ci-e2e-weekly.yml@<commit-sha>  # pinned — see docs/SECURITY.md §CI/CD Supply Chain
    with:
      target-url: https://staging.example.com
      smoke-endpoints: /health,/api/v1/users/me,/api/v1/products
```

## Contract Testing with Pact

*Conformance tier: `multi-service`. See docs/CONFORMANCE_TIERS.md — contract tests verify a boundary between two independently-deployed services. A single-service project has no boundary to verify; `make test-contract` should be left undefined rather than wired to a no-op.*

Contract tests run on every PR, replacing heavy E2E. They verify that service
providers still match consumer expectations without deploying the full stack.

### Quick Start

**Java** — Add to `pom.xml`:
```xml
<plugin>
  <groupId>au.com.dius.pact.provider</groupId>
  <artifactId>maven</artifactId>
  <version>4.6.15</version>
</plugin>
```

**Go** — Add test file `pact_provider_test.go`:
```go
func TestPactProvider(t *testing.T) {
    pact.VerifyProvider(t, types.VerifyRequest{
        Provider: "my-service",
        BrokerURL: os.Getenv("PACT_BROKER_URL"),
    })
}
```

**Node** — Add test file `test/pact/verify.spec.ts`:
```ts
await new Verifier({
  provider: 'my-service',
  pactBrokerUrl: process.env.PACT_BROKER_URL,
}).verifyProvider();
```

See `ci/templates/pact-*.yml` for full examples and local Pact Broker setup.

## Release Process

Releases are fully automated via [Semantic Release](https://semantic-release.gitbook.io/semantic-release/).
**No manual tagging. No `VERSION` file.** The version is derived from conventional commit messages
since the last release, and the git tag is the sole source of truth.

### Trigger

Semantic Release runs automatically after every successful merge to `main`. The release job in
`ci-release.yml` is conditioned on `github.ref_name == github.event.repository.default_branch`
(GitHub) or `$CI_COMMIT_BRANCH == $CI_DEFAULT_BRANCH` (GitLab).

### Why init-ci.sh doesn't wire the release job

The release bot is the one piece of CI the bootstrap deliberately does not
auto-generate. Three reasons:

- **Credentials are repo-owned, not bootstrappable.** Semantic Release needs a
  repo-scoped write token (`GH_TOKEN` with `contents: write`). `init-ci.sh`
  generates config and CI wiring, but it cannot provision secrets — every child
  release requires a human to add the secret in the repo's settings regardless.
  Generating a release workflow without that secret would create a permanently
  failing job, so the bootstrap leaves the wiring to the repo owner instead.
- **Release is an authority, not a job.** A release creates tags, publishes
  releases, and auto-commits `CHANGELOG.md` back to `main` (via
  `@semantic-release/git`). CI jobs are side-effect-free and safe to
  auto-generate; release changes repo state and publishes artifacts. Whether a
  repo gets a bot with that power — approval gates, release cadence, even
  whether it is versioned at all — is a per-repo ownership decision, not a
  bootstrap default.
- **Not every child repo has a release cadence.** Services under active change
  get tags; internal or experimental repos would get noisy releases. Opt-in
  lets each child decide.

This also explains the parent-vs-child asymmetry. The standards repo runs its
own `.github/workflows/release.yml`, but that is not a template children are
meant to copy: the standards repo is itself the released artifact children pin
via the `.standards/` submodule, so its bot is the parent's own wiring. A
child's release bot is a per-child opt-in decision, not a bootstrap template.

These claims match the tree. A default `init-ci.sh` run emits no `release:` job
and never prompts for `GH_TOKEN`; the `release:` job block in the generated
`ci.yml` example in [GitHub Actions: Child composes Parent](#github-actions-child-composes-parent)
exists in the docs only — default generation never produces it. The opt-in path
below (or the `init-ci.sh --with-release` generator flag) is what produces it.

### Opting in: wiring the release bot

Release is opt-in per child. Two paths produce the same wiring: the generator
flag (`./.standards/scripts/init-ci.sh --with-release`, which emits everything
below), or the manual steps — reproducible from the docs and the standards-repo
files they reference, with no other information needed.

1. **`.releaserc.json`** — a release job without config is broken, so the
   config comes first. For a child with a node backend or a frontend,
   `init-ci.sh` already generates it (`_gh_releaserc`) on every GitHub run. A
   Java-only or Go-only child copies `ci/templates/releaserc.json` to
   `.releaserc.json` manually. (With `init-ci.sh --with-release`, the script
   generates it for Java-only/Go-only children too; an existing
   `.releaserc.json` is never overwritten.)
2. **Add the `release:` job** to `.github/workflows/ci.yml`:

   ```yaml
   release:
     if: ${{ github.event_name == 'push' && github.ref_name == github.event.repository.default_branch }}
     uses: RexiAI/my-engineering-standards/.github/workflows/ci-release.yml@<commit-sha>  # pinned — see docs/SECURITY.md §CI/CD Supply Chain
     secrets:
       GH_TOKEN: ${{ secrets.GH_TOKEN }}
   ```

   The reusable workflow (`.github/workflows/ci-release.yml` in the
   standards repo) declares `GH_TOKEN` `required: true` and has no internal
   default-branch gate — the `if:` above (a push to the default branch) must
   live on the caller's job, and the secret key must be exactly `GH_TOKEN`
   (GitHub errors on an undeclared secret). The caller workflow must also
   grant `permissions: contents: write, issues: write, pull-requests: write`
   — `ci-release.yml` declares them, and a caller that allows less fails the
   whole run at startup (see §Reusable-workflow permissions).
3. **Add the secret.** On GitHub Actions, add a `GH_TOKEN` secret with
   `contents: write` (repo → Settings → Secrets and variables → Actions). On
   GitLab, the include path is `ci/gitlab/shared/ci-release.yml`: add
   `- local: .standards/ci/gitlab/shared/ci-release.yml` to the `include:`
   list and a `release:` job extending `.semantic-release`. The template's own
   default-branch rule applies, and the credential is a project access token
   with `write_repository` scope.

**The no-op boundary.** A child that never opts in is unaffected: a default
`init-ci.sh` run emits no release job and requires no `GH_TOKEN` secret, so
unit/lint/build CI stays green. Opting in is purely additive.

### Version bump rules

| Commit type | Version bump | Example |
|---|---|---|
| `fix:` | Patch (`0.0.X`) | `fix: handle null pointer in login` |
| `feat:` | Minor (`0.X.0`) | `feat: add password reset flow` |
| `feat!:` or `BREAKING CHANGE:` footer | Major (`X.0.0`) | `feat(api)!: change response format` |
| `chore:`, `docs:`, `test:`, `refactor:`, `ci:` | No release | maintenance — no tag created |

### What Semantic Release does

1. Reads commits since the last `vX.Y.Z` tag on `main`.
2. Computes the next version from commit types above.
3. Creates an annotated git tag `vX.Y.Z` on `main`.
4. Publishes a GitHub/GitLab release with auto-generated changelog.
5. Commits updated `CHANGELOG.md` back to `main` (via `@semantic-release/git`).

### Configuration

Copy `ci/templates/releaserc.json` to `.releaserc.json` in the child repo.
Required secrets: `GH_TOKEN` (GitHub) or a project access token with `write_repository` scope (GitLab).

See `templates/branch-protection.md` for required branch-protection settings that prevent
direct pushes to `main` (a prerequisite for the PR-only trunk workflow).

## PR Size Gate and Review-Gated Auto-Merge

Three reusable workflows gate auto-merge. Every caller pins them to a commit
SHA and wires them as required checks; no code from the PR head is executed.

| Workflow | Caller job / required context | Purpose |
|---|---|---|
| `ci-pr-size-gate.yml` | `pr-size` | changed-line count after exclusions, the 200/400 tiers, and `size-override` |
| `ci-pr-review-verdict.yml` | `review-verdict` | reads the review comment's `Review-Verdict:` line, fail-closed |
| `ci-pr-auto-merge.yml` | `pr-automerge` | re-verifies both gates, then arms native auto-merge or posts a comment |

### Size tiers

| Changed lines (after exclusions) | Tier | Exit |
|---|---|---|
| 0–200 | `auto` | 0 |
| 201–400 | `human` | 0 |
| > 400 | `blocked` | 1 |
| > 400 with an authorized `size-override` | `override` | 0 (never auto-merges) |

Only a CODEOWNER may authorize `size-override`: an individual `@user` token in
`.github/CODEOWNERS` (or `CODEOWNERS`, `docs/CODEOWNERS`) must match the actor
of the latest `labeled` event; a team handle never authorizes, and with no
CODEOWNERS file the repository owner authorizes.

### Exclusion classes

Excluded from the size count, and from auto-merge eligibility: lockfiles;
generated code (by path, or by an added `@generated` / `DO NOT EDIT` /
`Code generated by` marker line); snapshots; pure file deletions. Auto-merge is
additionally excluded for gate surface (`.github/workflows/`, `agents/`,
`scripts/check-*`, `opencode.json`), auth/secret code, database migrations, and
dependency manifests and lockfiles.

### Settings and mode

The repository Actions variable `PR_AUTOMERGE_MODE` selects the behaviour:
`report` is the default (and the value for unset, empty, or anything else), and
`live` is the only value that arms a merge. Live mode issues
`gh pr merge --auto --squash` only when every gate is green; report mode never
runs a merge command. Every repo that wires the workflows gets the same behavior:
there is no per-repo allowlist and no repository-name condition.

### Notification

One comment per `(head SHA, outcome)` is posted on the PR: mentioned CODEOWNERS
individuals (or the repository owner) see whether auto-merge is armed, would
have merged, or is blocked by an exclusion. The comment ends with
`<!-- pr-automerge: <outcome>:<head-sha> -->`, which suppresses a duplicate
post for the same head.

## PR Review Agent

A self-hosted PR review agent runs headless on every relevant PR event and posts
findings as a review comment. It is **review + suggest fixes only** — it never
edits files, never commits, never pushes, never merges, never rewrites the PR
title/summary or description. The following operations are disabled, both in the
agent's prompt and in its `permission` block: PR description generation
(`describe`), auto-improvement of the code (`improve`), auto-apply of the
agent's own suggestions, title/summary rewriting, auto-merge, and pushing
commits. The GitHub Actions workflow behind it (`shared/pr-review.yml`) grants
only `contents: read` + `pull-requests: write` (comment-only).

Every review comment also carries `Review-Verdict: pass` or
`Review-Verdict: findings` after its `Reviewed-SHA:` marker. The
`review-verdict` required check reads that line and fails closed on a missing,
duplicated, or unknown value. The review API keys
(`DEEPSEEK_API_KEY` / `OPENCODE_API_KEY`) remain **optional** and are not required checks — a child without a key gets a skipped review job — while the
`review-verdict` check is required when auto-merge is wired, so the two
statements do not contradict.

### Model and auth

- **Model**: the reviewer is part of the standard `{env:SPEC_*_MODEL}` roster
  (ADR 0003) — `opencode.json` resolves `{env:SPEC_PR_REVIEW_MODEL}` against
  the committed default in `config/model.local.env.example`, same override
  chain as every other agent (`agent.local.env` > `model.local.env` >
  committed example). The shared workflow additionally honors the
  `PR_REVIEW_MODEL` repository variable as an explicit per-repo override.
- **Default provider and endpoint**: DeepSeek official (ADR 0023). The
  committed `deepseek` provider block in `opencode.json` points at
  `https://api.deepseek.com/v1` and lists `deepseek-flash` (default) and
  `deepseek-v4-pro`. Another provider can be selected by setting the
  `PR_REVIEW_MODEL` repository variable; its provider block is then operator
  configuration in `opencode.json`, not documentation.
- **Auth**: the `DEEPSEEK_API_KEY` GitHub Actions secret, exported to the
  review run as the env var the `deepseek` provider block declares. A run with
  an explicit non-DeepSeek `PR_REVIEW_MODEL` uses `OPENCODE_API_KEY` instead,
  which is kept for compatibility with already-configured child repos. The step
  skips only when **both** secrets are unset; a rejected credential (invalid
  key, 401 unauthorized) also skips with a warning, never fails as a code
  defect. Neither is a required check. Values are **never committed** — only
  secret names appear in committed files, consistent with
  `docs/SECURITY.md §Secrets Management`.

### Opting in (child repos)

PR review is opt-in per child, mirroring `§Release Process`:

```bash
./.standards/scripts/init-ci.sh --with-pr-review --platform github
```

The flag appends a `pr-review` job to the generated `.github/workflows/ci.yml`
that calls `RexiAI/my-engineering-standards/.github/workflows/ci-pr-review.yml@<commit-sha>  # pinned — see docs/SECURITY.md §CI/CD Supply Chain`
with both `DEEPSEEK_API_KEY` (default DeepSeek provider) and
`OPENCODE_API_KEY` (optional non-DeepSeek override) mapped from the repo's
secrets, and prompts for both secrets during generation. Bootstrapped child
repos get the matching `deepseek` provider block from
`templates/opencode.json.bridge`. On `--platform gitlab` the flag prints a
warning and emits nothing — the shared workflow is GitHub Actions-only.

**The no-op boundary.** A child that never opts in is unaffected: a default
`init-ci.sh` run emits no `pr-review` job and requires no review secret, so
unit/lint/build CI stays green. The generated job delegates to the shared
workflow, whose review step is gated on the mapped key env var (`secrets` is
not a legal context in `if:`), so even an opted-in child without the key
configured gets a skipped job, never a failure. Opting in is purely additive.

### Cost and bounds

One review per relevant PR event, debounced to the latest head:

- **Latest-head debounce**: a per-PR `concurrency` group with
  `cancel-in-progress: true` cancels superseded runs, so only the latest head
  gets a live review.
- **Early exit when reviewed-and-green**: the shared workflow reads the PR's
  existing review comments for the `Reviewed-SHA:` marker; when the marker
  equals the current head SHA **and** all CI checks for that head pass (or were
  skipped), the model run is skipped entirely — no tokens are spent on a head
  that already has a review and green CI.
- **No re-review of an unchanged head**: a push that does not change the head
  SHA (no new commit) does not trigger a new review.
- **Failure is not skipped**: the early exit never applies while any check is
  failing, pending, or errored — a failing CI state always re-runs the review.

### Security boundary (accepted risk)

The agent reviews untrusted PR content (the diff and the repo it runs in), and
the PR author controls the repository content the model reads. Prompt-injection
from PR content is treated as an **accepted risk**: the agent is comment-only
(no edit/merge/push permission, verified both in config and in the workflow's
`permissions`), so even a successfully injected instruction cannot change repo
state. A malicious PR can at worst influence the text of a review comment on
its own PR. Human reviewers should treat agent comments as suggestions, not
authoritative security verdicts.

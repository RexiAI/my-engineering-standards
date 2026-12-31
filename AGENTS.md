# Engineering Standards

This repo contains shared engineering standards used across all projects. It's added as a `.standards/` git submodule in child repos. The `opencode.json` in each child repo points its `instructions` array at files in this submodule.

Before coding in any child repo, read the relevant docs from this submodule. The architecture, testing, deployment, security, coding, and git workflow standards are in `docs/`. Language-specific rules are in `language-specific/<lang>/SKILL.md`.

## General Rules

- Spec PR completeness: a spec PR is reported ready only when `docs/changes/<slug>.md` exists on the branch and `gh pr checks <n> --watch` has finished with every check passing; reporting from a partial check list is forbidden.
- Prefer layered architecture: controller → service → repository. — *advisory* (see §Enforcement status)
- Business logic belongs in services, never in controllers or repositories. — *advisory* (see §Enforcement status)
- Use dependency injection; avoid service locator or static state.
- Handle errors at the boundary (controller advice / middleware), return structured error responses.
- Every service must expose health endpoints (`/health`) that check all external dependencies. — *advisory* (see §Enforcement status)
- Log at boundaries of every service method. Use structured logging with trace IDs. — *advisory* (see §Enforcement status)
- Never commit secrets, credentials, or tokens. For small projects `.env` files are fine (always in `.gitignore`). For production, use a secrets manager.
- Write tests in layers: unit, acceptance, integration, e2e — see `docs/TESTING.md`. Use mutation testing to validate test quality (`production` tier, see `docs/CONFORMANCE_TIERS.md`).
- Design principles (KISS, DRY, YAGNI, SOLID, cyclomatic ≤6, property tests) are mechanically enforced by `scripts/check-code-principles.sh` — see `docs/CODING_CONVENTIONS.md §Design Principles`. The spec pipeline's Verifier runs it as an independent gate; run it standalone via the `check-principles` skill any time you want a design audit. A FAIL is a defect; a WARN is a review hint.
- Laws-of-UX hygiene on frontend CSS/JSX/TSX (Fitts's Law touch targets, semantic footer landmarks, form chunking) is mechanically checked by `scripts/check-ux-laws.sh`. For **any** PR that touches UI files (`*.tsx`, `*.jsx`, `*.css`, `*.html`) — including ad-hoc PRs outside `/spec` — apply the core Laws of UX in `skills/design-read/references/ux.md`, run `scripts/check-ux-laws.sh`, and run `npm run test:e2e` whenever `package.json` defines `test:e2e` before opening or pushing the PR.
- Orchestration wiring is mechanically checked by `scripts/check-orchestration.sh` — every `agent:`/`agent_type=`/backtick agent reference resolves to a real file under `agents/`, every skill cited in `agents/*.md` resolves under `skills/<name>/SKILL.md`, every `scripts/...` path cited in `agents/`, `commands/`, and `AGENTS.md` resolves (a `.sh`/`.ps1` twin counts), and every `docs/[A-Z_]+.md` / `language-specific/<lang>/SKILL.md` reference in `agents/*.md` resolves. Exit 0 = all orchestration references resolve; exit 1 = at least one broken reference. Section scoping of `docs/CODING_CONVENTIONS.md` references is checked separately by `scripts/check-doc-section-refs.sh` — every such reference in `agents/spec-*.md` and `commands/*.md` must name `§<Heading>` sections that resolve to exactly one `## ` heading, so no stage reads the whole 26 KB doc it does not need.
- Agent and skill standards (Agent Skills spec and established design principles) are mechanically checked by `scripts/check-skills.sh` — see `docs/AGENTS_AND_SKILLS.md`. Every `skills/*/SKILL.md` and `language-specific/*/SKILL.md` is validated for frontmatter compliance, name-directory matching, line limits, and reference structure. Exit 0 = all skills compliant.
- Agent prompt length is mechanically checked by `scripts/check-agent-line-cap.sh`, alongside `scripts/check-skills.sh` and `scripts/check-orchestration.sh` — every `agents/spec-*.md` must stay at or under 120 lines, because procedure that belongs in a stage doc under `docs/spec-pipeline/` or a script under `scripts/` is read on demand, not on every invocation. Exit 0 = every prompt within the cap.
- Use conventional commits: `feat:`, `fix:`, `chore:`, `docs:`, `test:`, `refactor:`.
- Never commit or push changes unless the user explicitly instructs it. Commits and pushes require manual confirmation. **Exception**: the spec pipeline's deterministic PR script (`scripts/open-spec-pr.sh`, ADR 0035) owns the sole T2 commit, push, and draft-PR carve-out, and only on a `spec/NNN-slug` branch after every configured quality gate is green — the builder's `30-report.md` records the gate results and `scripts/run-mutation.sh` appends its result. No LLM agent holds this carve-out.
- **All changes reach `main` via pull request. Direct push to `main` or `master` is forbidden — for humans and agents alike, with no exceptions.** This applies to this repo and every child repo. See `docs/GIT_WORKFLOW.md §Strategy: Trunk-Based Development` and `templates/branch-protection.md`.
- **Auto-merge authority.** An automatic merge may occur only through GitHub native auto-merge, on a pull request whose required checks (`pr-size`, `review-verdict`, CI) are green, and only when the repository variable `PR_AUTOMERGE_MODE` is `live` (`report` is the default). The pr-review agent still never merges — it reviews and comments only. The PR-only flow and the no-direct-push rule are unchanged. See `docs/CI_CD.md §PR Size Gate and Review-Gated Auto-Merge` and `templates/branch-protection.md`.
- **Never create git version tags.** Tags are created automatically by CI (Semantic Release) after a PR merges to `main`. See `docs/GIT_WORKFLOW.md §Versioning` and `docs/CI_CD.md §Release Process`.
- In plan mode, every plan must state whether the agent should auto-commit after completing the work or wait for user confirmation.
- Loops never skip L1 (report) on a production repo — see `docs/LOOP_ENGINEERING.md §Readiness levels`.
- Verify agent-delivered work against the live system before calling it done — a diff that compiles and a diff that works are different claims. For an API change, that means actually calling the endpoint (curl, a test client, whatever's fastest) and checking the response, not just reading the code and reasoning that it should work. Field-name mismatches, wrong status codes, and auth-header mistakes are exactly the class of bug that "looks right" in a diff and fails on the first real request.
- Every language guide lives at `language-specific/<lang>/SKILL.md` as a small entry point — project shape, always-rules, and pointers to the rest. Keep that file small; deep material lives in sibling files in the same directory (e.g. `PATTERNS.md`, `NATIVE.md`, `TESTING.md`). The index links to siblings; it does not embed them.

### Enforcement status

Four bullets above are marked `— *advisory* (see §Enforcement status)`. They state
three rules — the layering bullet and the business-logic bullet both express the
same layering rule. Advisory means reviewed in the PR, and not enforced by a gate:
nothing fails the build when one of them is violated, and a reviewer is the only
check.

| Rule | Status | Checked today by |
|---|---|---|
| Layered architecture (`controller → service → repository`) | advisory | PR review |
| `/health` checks every external dependency | advisory | PR review |
| Structured logging with trace IDs | advisory | PR review |

There is **no script check** for any of the three today, and adding one is a
`new spec` — not a silent promotion of the sentence into a gate. Each would need
runtime or cross-language structural analysis a static repo gate cannot do
honestly: a `/health` body is not provably dependency-complete from source text,
and "structured logging with trace IDs" is not statically checkable across
Java / Go / Node. Labelling them advisory is honest; a gate that only pretends to
check them is worse than none.

Rules that cite a `scripts/check-*.sh` gate are mechanically enforced: self-ci runs
that gate on every push and pull request, and a failure blocks the merge. The
enforced set is exactly the set named in the bullets above (design principles,
orchestration wiring, agent and skill standards) — if a rule has no such script,
it is not enforced, whatever its wording says.

## Language Selection

This project structure supports Java, Go, JavaScript/TypeScript (including NestJS backends), Python/FastAPI, Rust, Angular, Ionic/Capacitor, and React Native. Before writing code, read the language-specific `SKILL.md` in `language-specific/<lang>/` for conventions relevant to that stack.

| Stack | Guide | Deep dives |
|---|---|---|
| Java | `language-specific/java/SKILL.md` | `TESTING.md` |
| Go | `language-specific/go/SKILL.md` | — |
| JavaScript / TypeScript, NestJS | `language-specific/javascript/SKILL.md` | `PATTERNS.md`, `TESTING.md` |
| Angular | `language-specific/angular/SKILL.md` | `PATTERNS.md`, `TESTING.md` |
| Ionic / Capacitor | `language-specific/ionic/SKILL.md` | `PATTERNS.md`, `TESTING.md`, `NATIVE.md` |
| Python / FastAPI | `language-specific/python/SKILL.md` | `PATTERNS.md`, `TESTING.md` |
| Rust | `language-specific/rust/SKILL.md` | `PATTERNS.md`, `TESTING.md` |
| React Native | `language-specific/react-native/SKILL.md` | `PATTERNS.md`, `TESTING.md`, `NATIVE.md` |

Mobile stacks overlap: read `language-specific/react-native/SKILL.md` for the native-component model, `language-specific/ionic/SKILL.md` for the web-tech-plus-Capacitor model. Each states when the other is the better fit. An Ionic+Angular project reads both `language-specific/ionic/` and `language-specific/angular/`.

Every guide is distilled from official upstream documentation at a pinned version. The pins, source URLs, licences, and the upstream findings that constrain each guide are recorded in `docs/OFFICIAL_REFERENCES.md` — consult it before trusting a version-specific claim, and update it when you refresh a guide.

## Reading the Standards

- For features that touch multiple layers, read `docs/ARCHITECTURE.md` before designing.
- For any test file, read `docs/TESTING.md` first for the expected test structure and patterns.
- Read `docs/SECURITY.md` before implementing authentication, authorization, data handling, or configuration loading.
- Read `docs/GIT_WORKFLOW.md` before creating branches, commits, or PRs.
- Read `docs/RESILIENCE.md` before implementing retry, circuit breaker, timeout, or bulkhead logic.
- Read `docs/IDEMPOTENCY.md` before implementing any mutating endpoint.
- Read `docs/OBSERVABILITY.md` before implementing logging, metrics, or tracing.
- Read `docs/SAGA_PATTERN.md` and `docs/OUTBOX_PATTERN.md` before designing cross-service workflows.
- Read `docs/SCHEMA_EVOLUTION.md` before designing data models or APIs.
- Read `docs/CONTRACT_TESTING.md` before writing service integration tests.
- Read `skills/e2e-testing/SKILL.md` before writing or running E2E tests in a TS/Node or RN child repo — agentic E2E is the standard for that stack (docs/TESTING.md §Agentic E2E).
- Read `skills/modern-web-guidance/SKILL.md` before writing or reviewing any client-side HTML/CSS/JS — it is the authority on which web platform primitive to prefer (native `<dialog>`, Popover API, container queries, view transitions, `AbortSignal.timeout`, `Intl`) and carries the required fallbacks. For an audit, run its `legacy-scan` and verify each hit against the rule rubric.
- Read `skills/reverse-engineering/SKILL.md` when analyzing compiled, obfuscated, packed, or virtualized targets (binaries, APKs, WASM, firmware, bytecode, anti-debug logic). Default to offline local analysis and never upload proprietary binaries to third-party web decompilers.
- Read `docs/SPEC_PIPELINE.md` (the index; its §Stage files table maps each stage to its own file) before running `/spec` or `/build`, or before writing an informal spec under `specs/`.
- Read `docs/LOOP_ENGINEERING.md` before designing or running a loop (an automated agent cycle with durable state).
- Read `docs/AGENTS_AND_SKILLS.md` before creating or modifying any agent in `agents/` or skill in `skills/`/`language-specific/`.
- Read `docs/ANTIGRAVITY.md` when running or customizing subagents, pipeline skills (`/spec`, `/build`, `/autopilot`), or `PreToolUse` hooks in Google Antigravity (enforced by `scripts/check-antigravity.sh`).
- Read `docs/GOVERNANCE.md` before changing pipeline roles, the gate catalog, or billing constraints — trust tiers, model-assignment discipline, and the ADR requirement live there.
- Read `docs/OFFICIAL_REFERENCES.md` before citing external framework documentation, before trusting a version-specific claim in any `language-specific/` guide, or before refreshing a guide against new upstream releases.

## Model Configuration

This repo's spec pipeline agents are configured to use models via `opencode.json` `{env:SPEC_*_MODEL}` references. `config/model.local.env.example` ships placeholder values for every pipeline seat except the PR-review default recorded in ADR 0023 — no other provider or model is assumed. Real model ids live in the gitignored `config/model.local.env`; the pipeline does not run until you set them there. Docs otherwise carry no model or provider ids — switch models by editing your local override, never tracked files.

Per-machine values arrive via the gitignored repo-root `.envrc` (direnv). It
loads the committed `config/model.local.env.example` placeholders, then the
gitignored `config/model.local.env` override, then the gitignored
`config/agent.local.env` credentials — each via a `dotenv_if_exists` line
(later lines win; a dotenv line clobbers any pre-existing value). One-time
setup per machine: copy `templates/.envrc.example` to `.envrc`, run
`direnv allow`, and (to make the pipeline runnable) copy
`config/model.local.env.example` to `config/model.local.env` and fill in real
model ids. Switching a
model means editing `config/model.local.env` and restarting opencode — **no
commit, no PR**.
`scripts/check-model-env.sh` enforces structurally that `opencode.json` keeps no
literal model id and neither real env file is ever tracked; self-ci additionally
downloads a pinned opencode binary and runs `scripts/model-env.runtime-check.sh`
to verify the resolution behavior. See `docs/spec-pipeline/model-config.md §Model configuration` for the full
mechanism and precedence.

**Plugin triggers**: `rate_limit`, `quota_exceeded`, `5xx`, `timeout`, `overloaded`. Cooldown: 5 min; retry original after 15 min; max depth: 3.

## Per-machine agent environment (credentials)

Pipeline agents consume two GitHub credentials per machine — neither is ever
committed:

- `GITHUB_TOKEN` — GitHub MCP server auth (`okf/mcp-server-connection.md`) and
  PR diagnostic comments (`docs/TESTING.md`); fine-grained PAT with `repo` scope.
- `GH_TOKEN` — `gh` CLI / release automation (`docs/CI_CD.md` §Release Process);
  `scripts/open-spec-pr.sh` uses it when pushing the spec branch and opening the draft PR.

One-time setup per machine:

```bash
cp config/agent.local.env.example config/agent.local.env   # committed template → gitignored real file
# edit config/agent.local.env — fill in the real values
cp templates/.envrc.example .envrc                         # per-machine .envrc, gitignored
direnv allow                                               # load the .envrc at the repo root
```

The repo-root `.envrc` is direnv's per-directory source of truth: its
`dotenv_if_exists` lines load the committed model defaults, the per-machine
override, then `config/agent.local.env` — so the shell where `/spec` and
`/build` run (and every shell spawned from it) sees the credentials. A dotenv
line clobbers pre-existing exported variables; later lines win.

**Never commit `config/agent.local.env`.** That rule is structural, not
advisory: `.gitignore` covers it, `scripts/guard-env.sh` refuses to commit it
(self-ci + the file child repos wire into `.githooks/pre-commit` per
`docs/GIT_WORKFLOW.md` §Git Hooks), and `scripts/check-no-hardcoded-secrets.sh`
scans `agents/`, `commands/`, `scripts/`, `docs/` for literal credential values
on every push/PR.

## CI/CD Quality Gates (Saga & Outbox)

Automated gates enforce Saga and Outbox pattern compliance on every PR. Gates are conditional: `scripts/detect-saga-outbox.sh` sets `SAGA_DETECTED` and `OUTBOX_DETECTED` from changed files; all downstream gates skip when both are false.

**Wire gates into a child repo:** `scripts/init-ci.sh --with-saga`

| Gate | Script / Tool | Checks |
|---|---|---|
| Detection | `scripts/detect-saga-outbox.sh` | Sets `SAGA_DETECTED` / `OUTBOX_DETECTED` |
| Saga timeouts | `scripts/check-saga-timeouts.sh` | Every handler has a timeout annotation or `WithTimeout` |
| Saga tests | `scripts/check-saga-tests.sh` | Integration tests exist with compensation scenarios |
| Outbox schema | `scripts/lint-outbox-schema.sh` | Required columns, partial index on `published_at IS NULL`, cleanup |
| Outbox relay | `scripts/check-outbox-relay.sh` | Relay component and consumer dedup store exist |
| Java ArchUnit | `ci/templates/archunit/SagaArchRules.java` + `ci/templates/archunit/OutboxArchRules.java` | 9 structural rules (compensation, `@Transactional`, no direct broker, dedup) |
| Go AST lint | `ci/templates/go-saga-lint.go` | Compensation func, `WithTimeout`, no direct broker in saga files |
| Node ESLint | `ci/templates/eslint-saga-rules/saga-compensation.js` | `sagaStep()` must declare `compensate` and `timeout` |

- Read `docs/SAGA_PATTERN.md §CI Quality Gates` and `docs/OUTBOX_PATTERN.md §CI Quality Gates` before modifying gate scripts or adding saga/outbox code.
- Integration test templates: `ci/templates/tests/` (Java, Go, Node × Saga, Outbox).
- CI job definitions: `ci/gitlab/backend/ci-{java,go,node}.yml` (`.{lang}-saga-gates` hidden jobs).


<!-- headroom:rtk-instructions -->
# RTK (Rust Token Killer) - Token-Optimized Commands

When running shell commands, **always prefix with `rtk`**. This reduces context
usage by 60-90% with zero behavior change. If rtk has no filter for a command,
it passes through unchanged — so it is always safe to use.

## Key Commands
```bash
# Git (59-80% savings)
rtk git status          rtk git diff            rtk git log

# Files & Search (60-75% savings)
rtk ls <path>           rtk read <file>         rtk grep <pattern>
rtk find <pattern>      rtk diff <file>

# Test (90-99% savings) — shows failures only
rtk pytest tests/       rtk cargo test          rtk test <cmd>

# Build & Lint (80-90% savings) — shows errors only
rtk tsc                 rtk lint                rtk cargo build
rtk prettier --check    rtk mypy                rtk ruff check

# Analysis (70-90% savings)
rtk err <cmd>           rtk log <file>          rtk json <file>
rtk summary <cmd>       rtk deps                rtk env

# GitHub (26-87% savings)
rtk gh pr view <n>      rtk gh run list         rtk gh issue list

# Infrastructure (85% savings)
rtk docker ps           rtk kubectl get         rtk docker logs <c>

# Package managers (70-90% savings)
rtk pip list            rtk pnpm install        rtk npm run <script>
```

## Rules
- In command chains, prefix each segment: `rtk git add . && rtk git commit -m "msg"`
- For debugging, use raw command without rtk prefix
- `rtk proxy <cmd>` runs command without filtering but tracks usage
<!-- /headroom:rtk-instructions -->

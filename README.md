# Engineering Standards

Shared engineering standards for all projects, designed as a Git submodule (`.standards/`) in child repos.

## Usage

```bash
git submodule add git@github.com:RexiAI/my-engineering-standards.git .standards
./.standards/scripts/bootstrap.sh                    # Core + OpenCode wiring
./.standards/scripts/bootstrap.sh --with-antigravity # Add Google Antigravity (.agents/) wiring
```

## Antigravity Support

This repository works natively in **Google Antigravity** (`agy` CLI, Antigravity IDE, and Antigravity 2.0) via pure symlinks and manifests (no sync script):

- `AGENTS.md` loads automatically via hierarchical rule discovery.
- `.agents/skills.json` mounts all 20 shared and language-specific skills in place, and `.agents/skills/` exposes `/spec`, `/build`, and `/autopilot`.
- `.agents/agents -> ../agents` symlinks directly to the canonical agent definitions (enforced by `scripts/check-antigravity.sh`; headless CI `pr-review` remains OpenCode-compatible).
- `.agents/hooks.json` enforces `PreToolUse` command and file guardrails via `scripts/antigravity-pretool-guard.sh`.

Full architecture, child-repo bootstrap flags, and orchestration details: [`docs/ANTIGRAVITY.md`](docs/ANTIGRAVITY.md) and [`docs/adr/0030-antigravity-harness-adaptation.md`](docs/adr/0030-antigravity-harness-adaptation.md).

## Model Configuration (one-time setup)

The `spec-*` agents resolve their model from `{env:SPEC_*_MODEL}` references. Per-machine values arrive via the gitignored repo-root `.envrc` (direnv), which loads the committed `config/model.local.env.example` defaults, then the gitignored `config/model.local.env` override, then `config/agent.local.env` credentials — each via a `dotenv_if_exists` line (later lines win).

The committed example carries placeholders only — no provider or model is assumed. Put real `<provider>/<model>` ids in `config/model.local.env` before running `/spec` or `/build`.

One-time setup per machine:

```bash
eval "$(direnv hook bash)"          # wire the hook once in your shell profile
cp ./.standards/templates/.envrc.example .envrc  # per-machine copy, gitignored
direnv allow                        # load it at the repo root
```

Switching a model means editing the gitignored `config/model.local.env` and restarting OpenCode — no commit, no PR. See `docs/SPEC_PIPELINE.md` for details.

## Media Agents (provider-agnostic)

Four global opencode agents for image, video, and voice work, driven by a
user-configured backend contract (`~/.config/opencode/media/backends.json`) —
no provider, vendor CLI, or model id is assumed. Install with
`make install-media` (or `scripts/bootstrap-windows.ps1` on a clean Windows
machine), fill in the contract, then restart opencode. Contract, flows, and
troubleshooting: `docs/MEDIA_AGENTS.md`; decision record:
`docs/adr/0016-provider-agnostic-media-agents.md`.

## OKF — Operational Knowledge Framework

[`okf/`](okf/index.md) documents how we work with AI: practices, decisions, and runbooks for managing context windows, choosing between RAG and context stuffing, detecting context rot, and setting up MCP servers.

Child repos inherit OKF via symlink (created by `bootstrap.sh`):

```bash
.standards/okf -> okf
```

OpenCode loads OKF files automatically from `.standards/okf/*.md` via `instructions` in `opencode.json`.

## Structure

```
my-engineering-standards/
├── AGENTS.md                    # Master OpenCode rules
├── docs/
│   ├── ARCHITECTURE.md          # Layered architecture, modules, ADRs
│   ├── CI_CD.md                 # CI/CD pipeline design
│   ├── CODING_CONVENTIONS.md    # Naming, formatting, error handling
│   ├── CONTRACT_TESTING.md      # Pact contract tests
│   ├── DATA_STORAGE_DECISIONS.md# SQL vs NoSQL decision tree
│   ├── DEPLOYMENT.md            # Docker, quality gates
│   ├── EVENTUAL_CONSISTENCY.md  # Consistency model trade-offs
│   ├── GIT_WORKFLOW.md          # Branching, commits, PRs
│   ├── IDEMPOTENCY.md           # Retry-safe endpoints
│   ├── MESSAGE_DELIVERY.md      # Queues, DLQ, reliability
│   ├── OBSERVABILITY.md         # Tracing, metrics, alerting
│   ├── OFFICIAL_REFERENCES.md   # Upstream doc sources + version pins per stack
│   ├── OUTBOX_PATTERN.md        # Reliable event publishing
│   ├── RESILIENCE.md            # Circuit breaker, retry, timeout
│   ├── SAGA_PATTERN.md          # Distributed transaction coordination
│   ├── SCALABILITY.md           # Stateless, caching, load testing
│   ├── SCHEMA_EVOLUTION.md      # Protobuf, versioning, migrations
│   ├── SECURITY.md              # Auth, encryption, scanning
│   ├── STREAM_PROCESSING.md     # Kafka, windows, exactly-once
│   └── TESTING.md               # Three-layer testing strategy
├── agents/
│   ├── spec-specifier.md        # Stage 1: tasks + acceptance scenarios (+ conditional design read)
│   └── spec-builder.md          # Stage 2: tests, implementation, and structure in one pass
├── skills/
│   ├── design-taste-frontend/   # Anti-slop frontend design skill (vendored)
│   │   └── SKILL.md
│   ├── hallmark/                # Anti-AI-slop design system (v1.2.0, vendored, MIT)
│       ├── SKILL.md             # 66-gate slop test, 21 macrostructures, 20 themes
│       ├── LICENSE              # Upstream MIT notice (github.com/Nutlope/hallmark)
│       ├── references/          # genre files, components, verbs, upgrade techniques
│       ├── site/                # Vendored theme data the skill reads at runtime
│       │   ├── css/tokens.css   #   OKLCH palettes + per-theme axis values (21 themes)
│       │   ├── examples/        #   cobalt-01 canonical build
│       │   └── _tests/          #   03-maple-bakery, 05-tracejam-saas worked examples
│       └── docs/                # recipes.md, study-examples.md (human reading)
│   ├── modern-web-guidance/     # Modern web platform guidance (Apache-2.0, CLI-backed)
│   │   └── SKILL.md             # search/retrieve 475 upstream guides + legacy-scan audit
│   └── reverse-engineering/     # Binary/APK/WASM/firmware reverse engineering (vendored, MIT)
│       ├── SKILL.md             # Triage, static/dynamic analysis, anti-analysis, CTF/VM guides
│       ├── LICENSE              # Upstream MIT notice (github.com/zhaoxuya520/reverse-skill)
│       ├── dsl-vm-reverse/      # Custom JS DSL/VM interpreter reversing sub-skill
│       └── references/          # RE agent workflow, AI-assisted RE, OLLVM, non-PE cookbook
├── language-specific/           # One guide per stack; SKILL.md is the small entry
│   ├── java/SKILL.md            # Spring Boot, Maven (+ TESTING, checkstyle/pmd/spotbugs)
│   ├── go/SKILL.md              # Go, golangci (+ golangci.yml)
│   ├── javascript/SKILL.md      # TypeScript, React/Vite, Next.js, NestJS 12
│   ├── angular/SKILL.md         # Angular v22 (+ PATTERNS, TESTING)
│   ├── ionic/SKILL.md           # Ionic v9 + Capacitor (+ PATTERNS, TESTING, NATIVE)
│   ├── python/SKILL.md          # Python 3.10+, FastAPI, uv/ruff/mypy/pytest
│   ├── rust/SKILL.md            # Rust 1.99, edition 2024 (+ PATTERNS, TESTING)
│   └── react-native/SKILL.md    # Expo, TypeScript (+ PATTERNS, TESTING, NATIVE)
├── okf/                         # Operational Knowledge Framework (AI practices)
│   ├── index.md                 # Root index
│   ├── log.md                   # Changelog
│   ├── context-window-policy.md # Context management (caveman, RTK, headroom)
│   ├── when-to-use-rag.md       # RAG vs context stuffing decision
│   ├── detect-context-rot.md    # Context rot detection runbook
│   └── mcp-server-connection.md # MCP server setup runbook
├── templates/                   # Dockerfiles, gitignores, ADR, PR
├── ci/                          # CI templates & scripts
└── scripts/                     # bootstrap, init-ci
```

## Pinning Versions

```bash
cd .standards && git pull && cd ..
git add .standards && git commit -m "chore: bump engineering standards"
```

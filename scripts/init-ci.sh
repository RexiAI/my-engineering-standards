#!/bin/bash
set -euo pipefail

# ──────────────────────────────────────────────
# init-ci.sh — CI/CD Generator for Child Projects
# ──────────────────────────────────────────────
# Auto-detects languages, prompts for CI platform,
# generates CI files that inherit from parent templates.
#
# Usage:
#   Interactive:    ./.standards/scripts/init-ci.sh
#   Pre-filled:     ./.standards/scripts/init-ci.sh \
#                     --platform github \
#                     --backend java,go,node,python,rust \
#                     --frontend nextjs,react,angular,ionic,react-native,static \
#                     --registry ghcr.io
#   PR gates:       ./.standards/scripts/init-ci.sh --with-pr-size-gate
#                   ./.standards/scripts/init-ci.sh --with-pr-automerge
#
# Acceptance scenario coverage (spec 033, docs/spec-pipeline/specifier.md §Scenario format):
#   AC-033-31  usage line and invalid-flag error text updated together
#   AC-033-32  --backend python accepted; emits the self-contained
#              ci/templates/child-ci-python.yml as .github/workflows/ci-python.yml
#              (no ci-python.yml reusable workflow exists yet — ADR 0006 D4)
#   AC-033-33  --backend rust accepted; emits child-ci-rust.yml the same way
#   AC-033-34  --frontend ionic accepted; wires the Angular workflow
#              (ci-angular.yml on GitHub, ci/gitlab/frontend/ci-angular.yml on
#              GitLab) until a dedicated Ionic workflow exists
#
# Acceptance scenario coverage (spec 022, docs/spec-pipeline/specifier.md §Scenario format):
#   AC-022-01  docs/CI_CD.md §Release Process rationale — why the bootstrap does
#              not auto-wire release (credentials repo-owned, release as an
#              authority, opt-in cadence, parent-vs-child asymmetry)
#   AC-022-02  docs/CI_CD.md §Release Process opt-in steps + no-op child boundary
#   AC-022-03  this script: --with-release flag (GitHub + GitLab generation,
#              GH_TOKEN prompt + summary, .releaserc.json coupling)
#   AC-022-04  self-CI gates green (make lint / validate-all, orchestration,
#              skills, bash -n, no CRLF, scoped git status)
#   AC-024-04-01/02/03  init-ci.sh --with-pr-review flag parse (usage line),
#                       pr-review job emission into ci.yml, byte-compatible
#                       default output without the flag
#   AC-024-04-04/05     OPENCODE_API_KEY secret prompt gated on the flag
#   AC-024-04-06        summary lists OPENCODE_API_KEY
#   AC-024-04-07/08     GitLab warning no-op / both-platforms emission
# ──────────────────────────────────────────────

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'

# Commit SHA this repo's own reusable workflows are pinned to when generated
# into a child repo (spec 026, AC-026-13; docs/SECURITY.md §CI/CD Supply
# Chain §Pin third-party Actions and reusable workflows to a commit SHA).
# Never `@main` — a floating ref means every child repo picks up whatever
# lands on this repo's main branch next, with no review on the child's side.
# Bump deliberately when this repo's reusable workflows change in a way
# child repos should pick up; update every `@${STANDARDS_PIN}` below together.
# The PR-review job carries its own pin, bumped together with
# .github/workflows/pr-review.yml when the shared review contract changes.
STANDARDS_PIN="21046d96796467f8238d6d613ce3a552bf3fced0"

info()  { echo -e "${CYAN}ℹ${NC} $1"; }
ok()    { echo -e "${GREEN}✔${NC} $1"; }
warn()  { echo -e "${YELLOW}⚠${NC} $1"; }
err()   { echo -e "${RED}✘${NC} $1"; }

# ── Parse CLI flags ───────────────────────────
CI_FLAG=""
BACKEND_FLAG=""
FRONTEND_FLAG=""
REGISTRY_FLAG=""
WITH_SAGA_FLAG=""
WITH_DEPLOY_FLAG=""
WITH_RELEASE_FLAG=""
WITH_PR_REVIEW_FLAG=""
WITH_PR_SIZE_GATE_FLAG=""
WITH_PR_AUTOMERGE_FLAG=""
DEPLOY_TOOL="kamal"

while [[ $# -gt 0 ]]; do
  case $1 in
    --platform)
      CI_FLAG="$2"
      shift 2
      ;;
    --backend)
      BACKEND_FLAG="$2"
      shift 2
      ;;
    --frontend)
      FRONTEND_FLAG="$2"
      shift 2
      ;;
    --registry)
      REGISTRY_FLAG="$2"
      shift 2
      ;;
    --with-saga)
      WITH_SAGA_FLAG="true"
      shift
      ;;
    --with-deploy)
      WITH_DEPLOY_FLAG="true"
      shift
      ;;
    --with-release)
      # Opt-in Semantic Release wiring (AC-022-03-01): emits the release job
      # via the reusable include on both platforms, prompts for GH_TOKEN, and
      # couples .releaserc.json for Java/Go-only children (AC-022-03-04/08).
      WITH_RELEASE_FLAG="true"
      shift
      ;;
    --with-pr-review)
      # Opt-in PR review agent wiring (AC-024-04-01): emits the pr-review job
      # calling the shared reusable workflow, prompts for OPENCODE_API_KEY, and
      # lists the secret in the GitHub next steps. GitHub Actions-only — on
      # GitLab the flag prints a warning and emits nothing (AC-024-04-07).
      WITH_PR_REVIEW_FLAG="true"
      shift
      ;;
    --with-pr-size-gate)
      # Opt-in `pr-size` required check (spec 045, AC-045-10-01). GitHub
      # Actions-only: on GitLab the flag warns and emits nothing.
      WITH_PR_SIZE_GATE_FLAG="true"
      shift
      ;;
    --with-pr-automerge)
      # Opt-in review-verdict + pr-automerge wiring, plus the pr-size job they
      # depend on (spec 045, AC-045-10-01). Report-only until the repository
      # variable PR_AUTOMERGE_MODE is `live`. GitHub Actions-only.
      WITH_PR_AUTOMERGE_FLAG="true"
      shift
      ;;
    --deploy-tool)
      DEPLOY_TOOL="$2"
      WITH_DEPLOY_FLAG="true"
      shift 2
      ;;
    *)
      err "Unknown flag: $1"
      echo "Usage: $0 [--platform github|gitlab|both] [--backend java,go,node,python,rust] [--frontend nextjs,react,angular,ionic,react-native,static] [--registry ghcr.io] [--with-saga] [--with-deploy] [--deploy-tool kamal|dokku|ssh] [--with-release] [--with-pr-review] [--with-pr-size-gate] [--with-pr-automerge]"
      exit 1
      ;;
  esac
done

case "$DEPLOY_TOOL" in
  kamal|dokku|ssh) ;;
  *) err "Invalid --deploy-tool '$DEPLOY_TOOL' (expected kamal|dokku|ssh)"; exit 1 ;;
esac

# ── Detect project root ───────────────────────
PROJECT_ROOT=""
if [ -d ".standards" ]; then
  PROJECT_ROOT=$(pwd)
elif [ -f ".standards" ]; then
  PROJECT_ROOT=$(pwd)
else
  PARENT=$(dirname "$(pwd)")
  if [ -d "$PARENT/.standards" ]; then
    PROJECT_ROOT=$PARENT
  else
    err "Can't find .standards/ directory. Run from project root."
    exit 1
  fi
fi

STANDARDS_DIR="$PROJECT_ROOT/.standards"
cd "$PROJECT_ROOT"

ok "Project root: $PROJECT_ROOT"
ok "Standards found: $STANDARDS_DIR"

# ── Step 1: Detect / use backend languages ────
detect_backend() {
  BACKEND=()
  [ -f pom.xml ] && BACKEND+=("java")
  [ -f go.mod ]  && BACKEND+=("go")

  if [ ${#BACKEND[@]} -eq 0 ]; then
    warn "No backend files detected (pom.xml / go.mod)"
    _prompt_backend
  fi
  [ ${#BACKEND[@]} -gt 0 ] && info "Backend: ${BACKEND[*]}"
  true
}

# Interactive fallback when no backend files are found. Sets the BACKEND global.
_prompt_backend() {
  if [ ! -t 0 ]; then
    warn "Non-interactive stdin — defaulting to no backend. Pass --backend to set one."
    return 0
  fi

  echo ""
  echo "Select backend language (or None):"
  local -A values=(
    [Java]=java
    [Go]=go
  )
  select L in "Java" "Go" "None" "Cancel"; do
    local v="${values[$L]:-}"
    if [ -n "$v" ]; then
      BACKEND=("$v")
      return 0
    fi
    [ "$L" = "None" ]   && return 0
    [ "$L" = "Cancel" ] && exit 1
  done
  true
}

# ── Step 1b: Detect / use frontend type ───────
detect_frontend() {
  FRONTEND=""
  if [ -f package.json ]; then
    FRONTEND="$(_detect_frontend_pkg)"
  fi
  if [ -z "$FRONTEND" ]; then
    _prompt_frontend
  fi
  [ -n "$FRONTEND" ] && info "Frontend: $FRONTEND"
  true
}

# Marker precedence matters: an Expo app also lists "react" and
# "react-native", so the more specific markers must win before "react".
_detect_frontend_pkg() {
  if grep -qE '"(expo|react-native)"' package.json 2>/dev/null; then
    echo "react-native"; return 0
  fi
  if grep -q '"next"' package.json 2>/dev/null; then
    echo "nextjs"; return 0
  fi
  if grep -q '"react"' package.json 2>/dev/null; then
    echo "react"; return 0
  fi
  if grep -q '"@angular"' package.json 2>/dev/null; then
    echo "angular"; return 0
  fi
  echo ""
}

# Interactive fallback when no frontend marker is found. Sets the FRONTEND global.
_prompt_frontend() {
  if [ ! -t 0 ]; then
    warn "No frontend detected, non-interactive stdin — defaulting to none. Pass --frontend to set one."
    return 0
  fi

  echo ""
  echo "Select frontend type (or None):"
  local -A values=(
    [Next.js]=nextjs
    ["React (Vite)"]=react
    [Angular]=angular
    ["React Native (Expo)"]=react-native
    ["Static HTML"]=static
  )
  select F in "Next.js" "React (Vite)" "Angular" "React Native (Expo)" "Static HTML" "None" "Cancel"; do
    local v="${values[$F]:-}"
    if [ -n "$v" ]; then
      FRONTEND="$v"
      return 0
    fi
    [ "$F" = "None" ]   && return 0
    [ "$F" = "Cancel" ] && exit 1
  done
  true
}

if [ -n "$BACKEND_FLAG" ]; then
  IFS=',' read -ra BACKEND <<< "$BACKEND_FLAG"
  info "Backend from flag: ${BACKEND[*]}"
else
  detect_backend
fi

if [ -n "$FRONTEND_FLAG" ]; then
  FRONTEND="$FRONTEND_FLAG"
  info "Frontend from flag: $FRONTEND"
else
  detect_frontend
fi

# ── Step 2: Select CI platform ────────────────
if [ -n "$CI_FLAG" ]; then
  CI="$CI_FLAG"
  ok "CI platform from flag: $CI"
else
  echo ""
  info "Select CI platform:"
  select CI_PLATFORM in "GitHub Actions" "GitLab CI" "Both" "Cancel"; do
    case $CI_PLATFORM in
      "GitHub Actions") CI="github"; break;;
      "GitLab CI")      CI="gitlab"; break;;
      "Both")           CI="both"; break;;
      "Cancel")         exit 1;;
    esac
  done
  ok "CI platform: $CI_PLATFORM"
fi

# ── Step 3: Ask for secrets ───────────────────
collect_secrets() {
  GHCR_TOKEN=""; MAVEN_USERNAME=""; MAVEN_PASSWORD=""; NPM_TOKEN=""; EXPO_TOKEN=""; SONAR_TOKEN=""; PACT_BROKER_URL=""; GH_TOKEN=""; DEEPSEEK_API_KEY=""; OPENCODE_API_KEY=""

  if [ ! -t 0 ]; then
    info "Non-interactive stdin — skipping secrets prompt (add secrets manually later)."
    return
  fi

  echo ""
  info "Optional: Add CI secrets now? These go into the generated files as placeholders."
  echo "1) Yes, add secrets placeholders"
  echo "2) Skip (add secrets manually later)"
  read -r SECRETS_CHOICE

  if [ "$SECRETS_CHOICE" != "1" ]; then
    return
  fi

  _prompt_secrets
}

# One read per secret, gated on the language/frontend flags that use it.
_prompt_secrets() {
  read -rp "  GHCR_TOKEN: " GHCR_TOKEN
  if [[ " ${BACKEND[*]} " =~ "java" ]]; then
    read -rp "  MAVEN_USERNAME: " MAVEN_USERNAME
    read -rp "  MAVEN_PASSWORD: " MAVEN_PASSWORD
  fi
  if _wants_npm_token; then
    read -rp "  NPM_TOKEN: " NPM_TOKEN
  fi
  if [ "$FRONTEND" = "react-native" ]; then
    read -rp "  EXPO_TOKEN: " EXPO_TOKEN
  fi
  read -rp "  SONAR_TOKEN (optional): " SONAR_TOKEN
  read -rp "  PACT_BROKER_URL (optional): " PACT_BROKER_URL
  if [ "$WITH_RELEASE_FLAG" = "true" ]; then
    # Release is opt-in (AC-022-03-05): GH_TOKEN is only prompted when the
    # flag is set — a child that never opts in has no required secret.
    read -rp "  GH_TOKEN (Semantic Release, opt-in): " GH_TOKEN
  fi
  if [ "$WITH_PR_REVIEW_FLAG" = "true" ]; then
    # PR review is opt-in (AC-024-04-04/05): the review keys are only prompted
    # when the flag is set — a child that never opts in has no required secret.
    read -rp "  DEEPSEEK_API_KEY (PR review agent, opt-in): " DEEPSEEK_API_KEY
    read -rp "  OPENCODE_API_KEY (PR review agent, opt-in): " OPENCODE_API_KEY
  fi
}

# NPM_TOKEN is prompted when there is a node backend or any frontend.
_wants_npm_token() {
  _has_node_backend && return 0
  [ -n "$FRONTEND" ] && return 0
  return 1
}

collect_secrets

# ── Step 4: Generate files ────────────────────
# Caller-side permission cap (docs/SECURITY.md §CI/CD Supply Chain §Caller
# workflows must grant what a reusable workflow declares). A called workflow can
# never hold more GITHUB_TOKEN permissions than its CALLER grants; when the
# callee declares more than the caller allows, GitHub fails the run at startup
# ("The workflow is requesting 'packages: write', but is only allowed
# 'packages: read'") — which is what happens under an org-default read-only
# token when this block is omitted. Grant the union of what the callees wired
# below declare:
#   ci-<backend> / ci-<frontend>: contents: read, packages: write
#   ci-deploy-*:                  contents: read, packages: read
#   ci-release:                   contents: write, issues: write, pull-requests: write
#   ci-pr-review:                 contents: read, pull-requests: write
_caller_permissions() { # → CALLER_CONTENTS_PERM / CALLER_EXTRA_PERMS
  CALLER_CONTENTS_PERM="read"
  CALLER_EXTRA_PERMS=""
  local want_pr=false issues_scope=""
  if [ "$WITH_RELEASE_FLAG" = "true" ]; then
    CALLER_CONTENTS_PERM="write"
    issues_scope="  issues: write"
    want_pr=true
  fi
  if [ "$WITH_PR_REVIEW_FLAG" = "true" ] || [ "$WITH_PR_AUTOMERGE_FLAG" = "true" ]; then
    want_pr=true
  fi
  if [ "$WITH_PR_SIZE_GATE_FLAG" = "true" ] || [ "$WITH_PR_AUTOMERGE_FLAG" = "true" ]; then
    # ci-pr-size-gate.yml reads the issue timeline, which the caller must grant.
    if [ -z "$issues_scope" ]; then issues_scope="  issues: read"; fi
  fi
  if [ "$WITH_PR_AUTOMERGE_FLAG" = "true" ]; then
    # The called auto-merge workflow's arming job declares contents: write.
    CALLER_CONTENTS_PERM="write"
  fi
  CALLER_EXTRA_PERMS="$issues_scope"
  if [ "$want_pr" = true ]; then
    if [ -n "$CALLER_EXTRA_PERMS" ]; then
      CALLER_EXTRA_PERMS="$CALLER_EXTRA_PERMS
  pull-requests: write"
    else
      CALLER_EXTRA_PERMS="  pull-requests: write"
    fi
  fi
}

generate_github_ci() {
  local target="$PROJECT_ROOT/.github/workflows/ci.yml"
  local registry="${REGISTRY_FLAG:-ghcr.io}"
  local saga_enabled="${WITH_SAGA_FLAG:-false}"

  mkdir -p "$PROJECT_ROOT/.github/workflows"

  _caller_permissions

  cat > "$target" << EOF
name: CI

on:
  push:
    branches: [main]
  pull_request:
    branches: [main]
  workflow_dispatch:

permissions:
  contents: ${CALLER_CONTENTS_PERM}
  packages: write
EOF
  if [ -n "$CALLER_EXTRA_PERMS" ]; then
    printf '%s\n' "$CALLER_EXTRA_PERMS" >> "$target"
  fi
  printf '\njobs:\n' >> "$target"

  if [ "$saga_enabled" = "true" ]; then
    echo "  NOTE: saga/outbox CI gates are GitLab-only right now; GitHub Actions workflow has no gate job." >&2
  fi

  for lang in "${BACKEND[@]}"; do
    _gh_backend_job "$target" "$registry" "$lang"
  done

  _gh_frontend_job "$target" "$registry"

  _gh_deploy_job "$target"

  _gh_release_job "$target"

  _gh_pr_review_job "$target"

  _gh_pr_gate_jobs "$target"

  ok "Generated: .github/workflows/ci.yml"

  # Copy saga templates when --with-saga
  if [ "$saga_enabled" = "true" ]; then
    _copy_saga_templates
  fi

  _gh_dependabot
  _gh_releaserc
  _copy_go_makefile
}

# One backend job per language. java/go/node call the shared reusable
# workflow; python/rust have no reusable workflow yet (ADR 0006 D4 scopes them
# to ci/templates/), so they get the self-contained template copied instead of
# a delegator pointing at a workflow nobody ships (AC-033-32/33).
_gh_backend_job() {
  local target="$1" registry="$2" lang="$3"
  if ! _backend_has_delegator "$lang"; then
    _copy_selfcontained_backend "$lang"
    return 0
  fi

  cat >> "$target" << EOF
  backend-ci-${lang}:
    uses: RexiAI/my-engineering-standards/.github/workflows/ci-${lang}.yml@${STANDARDS_PIN} # pinned; bump deliberately, never track a branch
    with:
      docker-registry: $registry
    secrets:
      GHCR_TOKEN: \${{ secrets.GHCR_TOKEN }}
      PACT_BROKER_URL: \${{ secrets.PACT_BROKER_URL }}
EOF
}

# False only for the languages whose reusable workflow does not exist yet.
_backend_has_delegator() {
  case "$1" in
    python|rust) return 1 ;;
  esac
  return 0
}

_backend_child_template() {
  case "$1" in
    python) echo "child-ci-python.yml" ;;
    rust)   echo "child-ci-rust.yml" ;;
    *)      echo "" ;;
  esac
}

# Copy the self-contained child CI template into .github/workflows/ci-<lang>.yml.
# Never overwrites an existing file.
_copy_selfcontained_backend() {
  local lang="$1" tpl dest
  tpl="$(_backend_child_template "$lang")"
  if [ -z "$tpl" ]; then
    warn "No CI template for backend '$lang' — nothing emitted"
    return 0
  fi
  dest="$PROJECT_ROOT/.github/workflows/ci-${lang}.yml"
  if [ -f "$dest" ]; then
    info "Kept existing .github/workflows/ci-${lang}.yml"
    return 0
  fi
  mkdir -p "$PROJECT_ROOT/.github/workflows"
  cp "$STANDARDS_DIR/ci/templates/$tpl" "$dest"
  ok "Generated: .github/workflows/ci-${lang}.yml (self-contained: ci/templates/$tpl)"
}

# Deploy job for production, appended only when --with-deploy is set.
_gh_deploy_job() {
  local target="$1"
  [ "$WITH_DEPLOY_FLAG" != "true" ] && return 0

  cat >> "$target" << EOF

  deploy:
    needs: [$(_gh_deploy_needs)]
    if: \${{ github.event_name == 'push' && github.ref_name == github.event.repository.default_branch }}
    uses: RexiAI/my-engineering-standards/.github/workflows/ci-deploy-${DEPLOY_TOOL}.yml@${STANDARDS_PIN} # pinned; bump deliberately, never track a branch
    with:
      service-name: ""
      docker-registry: \$registry
    secrets:
      SSH_HOST: \${{ secrets.SSH_HOST }}
      SSH_USER: \${{ secrets.SSH_USER }}
      SSH_PRIVATE_KEY: \${{ secrets.SSH_PRIVATE_KEY }}
      SSH_PORT: \${{ secrets.SSH_PORT }}
      GHCR_TOKEN: \${{ secrets.GHCR_TOKEN }}
EOF
  ok "Added deploy job to ci.yml (configure SSH_HOST, SSH_USER, SSH_PRIVATE_KEY secrets)"
  info "Deploy tool: ${DEPLOY_TOOL}. Run ./.standards/scripts/init-deploy.sh --deploy-tool ${DEPLOY_TOOL} to set up deploy config"
}

# Release job for Semantic Release, appended only when --with-release is set.
# The reusable ci-release.yml declares a required GH_TOKEN secret but has no
# internal default-branch gate — the condition lives on this job, mirroring
# _gh_deploy_job. No separate release.yml workflow is emitted (AC-022-03-02).
_gh_release_job() {
  local target="$1"
  # Regression guard (AC-022-03-03): without --with-release the default output
  # is byte-compatible with today — no release job, no GH_TOKEN line.
  [ "$WITH_RELEASE_FLAG" != "true" ] && return 0

  cat >> "$target" << EOF

  release:
    if: \${{ github.event_name == 'push' && github.ref_name == github.event.repository.default_branch }}
    uses: RexiAI/my-engineering-standards/.github/workflows/ci-release.yml@${STANDARDS_PIN} # pinned; bump deliberately, never track a branch
    secrets:
      GH_TOKEN: \${{ secrets.GH_TOKEN }}
EOF
  ok "Added release job to ci.yml (Semantic Release, default-branch push)"
  info "Set the GH_TOKEN secret (contents: write) in GitHub → Settings → Secrets and variables → Actions"
}

# PR review job for the pr-review agent, appended only when --with-pr-review is
# set. The job calls the shared reusable workflow; reviews are per-PR, so there
# is no default-branch gate — but the job must not run on push events (where
# github.event.pull_request is empty), hence the event_name guard. The job is
# secret-guarded: a child without either review key gets a skipped job, never a
# failure. GitHub Actions-only (AC-024-04-07): on GitLab the flag prints a
# warning and emits nothing.
_gh_pr_review_job() {
  local target="$1"
  # Regression guard (AC-024-04-03): without --with-pr-review the default
  # output is byte-compatible with today — no pr-review job, no review-key line.
  [ "$WITH_PR_REVIEW_FLAG" != "true" ] && return 0

  cat >> "$target" << EOF

  pr-review:
    if: \${{ github.event_name == 'pull_request' && (secrets.DEEPSEEK_API_KEY != '' || secrets.OPENCODE_API_KEY != '') }}
    uses: RexiAI/my-engineering-standards/.github/workflows/ci-pr-review.yml@ff8abc2226738d6addb7dda17c68e186dc199b33 # pinned; bump deliberately, never track a branch
    with:
      pr-number: \${{ github.event.pull_request.number }}
      head-sha: \${{ github.event.pull_request.head.sha }}
    secrets:
      DEEPSEEK_API_KEY: \${{ secrets.DEEPSEEK_API_KEY }}
      OPENCODE_API_KEY: \${{ secrets.OPENCODE_API_KEY }}
EOF
  ok "Added pr-review job to ci.yml (PR review agent, per-PR)"
  info "Set the DEEPSEEK_API_KEY secret (default DeepSeek provider) in GitHub → Settings → Secrets and variables → Actions"
  info "Optional: set OPENCODE_API_KEY for a non-DeepSeek PR_REVIEW_MODEL override"
}

# PR gate jobs (spec 045, AC-045-10): `pr-size` is emitted by either flag;
# `review-verdict` and `pr-automerge` only by --with-pr-automerge. Each job is
# emitted exactly once when both flags are given. The reusable workflows are
# GitHub Actions-only, so on GitLab the flags only warn (see generate_gitlab).
_gh_pr_gate_jobs() {
  local target="$1"
  if [ "$WITH_PR_SIZE_GATE_FLAG" = "true" ] || [ "$WITH_PR_AUTOMERGE_FLAG" = "true" ]; then
    _gh_pr_size_job "$target"
  fi
  if [ "$WITH_PR_AUTOMERGE_FLAG" = "true" ]; then
    _gh_review_verdict_job "$target"
    _gh_pr_automerge_job "$target"
  fi
}

_gh_pr_size_job() {
  local target="$1"
  cat >> "$target" << EOF

  pr-size:
    if: \${{ github.event_name == 'pull_request' }}
    uses: RexiAI/my-engineering-standards/.github/workflows/ci-pr-size-gate.yml@${STANDARDS_PIN} # pinned; bump deliberately, never track a branch
    with:
      pr-number: \${{ github.event.pull_request.number }}
      base-sha: \${{ github.event.pull_request.base.sha }}
      head-sha: \${{ github.event.pull_request.head.sha }}
      base-ref: \${{ github.event.pull_request.base.ref }}
EOF
  ok "Added pr-size job to ci.yml (required check: changed-line tiers)"
}

_gh_review_verdict_job() {
  local target="$1"
  cat >> "$target" << EOF

  review-verdict:
    if: \${{ github.event_name == 'pull_request' }}
    uses: RexiAI/my-engineering-standards/.github/workflows/ci-pr-review-verdict.yml@${STANDARDS_PIN} # pinned; bump deliberately, never track a branch
    with:
      pr-number: \${{ github.event.pull_request.number }}
      head-sha: \${{ github.event.pull_request.head.sha }}
EOF
  ok "Added review-verdict job to ci.yml (required check: review verdict)"
}

_gh_pr_automerge_job() {
  local target="$1"
  cat >> "$target" << EOF

  pr-automerge:
    if: \${{ github.event_name == 'pull_request' }}
    needs: [pr-size, review-verdict]
    uses: RexiAI/my-engineering-standards/.github/workflows/ci-pr-auto-merge.yml@${STANDARDS_PIN} # pinned; bump deliberately, never track a branch
    permissions:
      contents: write
      issues: read
      pull-requests: write
    with:
      pr-number: \${{ github.event.pull_request.number }}
      base-sha: \${{ github.event.pull_request.base.sha }}
      head-sha: \${{ github.event.pull_request.head.sha }}
      base-ref: \${{ github.event.pull_request.base.ref }}
EOF
  ok "Added pr-automerge job to ci.yml (report-only unless PR_AUTOMERGE_MODE is set to live)"
}

# Frontend job block: react-native swaps the docker-registry/GHCR pair for a
# node-version/EXPO_TOKEN pair (EAS builds remotely, no registry push).
# Ionic shares the Angular workflow until a dedicated ci-ionic.yml exists
# (AC-033-34).
_gh_frontend_job() {
  local target="$1"
  local registry="$2"
  [ -z "$FRONTEND" ] && return 0

  local workflow
  case "$FRONTEND" in
    ionic) workflow="ci-angular.yml" ;;
    *)     workflow="ci-${FRONTEND}.yml" ;;
  esac
  local with_block="      docker-registry: $registry"
  local secrets_block="       GHCR_TOKEN: \${{ secrets.GHCR_TOKEN }}"
  if [ "$FRONTEND" = "react-native" ]; then
    workflow="ci-react-native.yml"
    with_block="      node-version: \"22\""
    secrets_block="      EXPO_TOKEN: \${{ secrets.EXPO_TOKEN }}"
  fi

  cat >> "$target" << EOF
  frontend-ci:
    uses: RexiAI/my-engineering-standards/.github/workflows/${workflow}@${STANDARDS_PIN} # pinned; bump deliberately, never track a branch
    with:
${with_block}
    secrets:
${secrets_block}
EOF
}

# Comma-separated needs list for the GitHub deploy job (backend + optional frontend).
_gh_deploy_needs() {
  local needs_list=""
  local lang
  for lang in "${BACKEND[@]}"; do
    # Only languages that emit a backend-ci-<lang> job can be a dependency.
    _backend_has_delegator "$lang" || continue
    if [ -n "$needs_list" ]; then
      needs_list="${needs_list}, backend-ci-${lang}"
    else
      needs_list="backend-ci-${lang}"
    fi
  done
  if [ -n "$FRONTEND" ]; then
    if [ -n "$needs_list" ]; then
      needs_list="${needs_list}, frontend-ci"
    else
      needs_list="frontend-ci"
    fi
  fi
  echo "$needs_list"
}

_gh_dependabot() {
  [ -f "$PROJECT_ROOT/.github/dependabot.yml" ] && return 0
  mkdir -p "$PROJECT_ROOT/.github"
  sed "s/LANG_ECOSYSTEM/$(_dependabot_ecosystem)/g" "$STANDARDS_DIR/ci/templates/dependabot.yml" \
    > "$PROJECT_ROOT/.github/dependabot.yml"
  ok "Generated: .github/dependabot.yml"
}

# Last backend language wins (the original loop semantics).
_dependabot_ecosystem() {
  local eco="npm"
  local lang
  for lang in "${BACKEND[@]}"; do
    case $lang in
      java) eco="maven";;
      go)   eco="gomod";;
      node) eco="npm";;
    esac
  done
  echo "$eco"
}

_gh_releaserc() {
  # Never overwrite an existing .releaserc.json (AC-022-03-04/08).
  [ -f "$PROJECT_ROOT/.releaserc.json" ] && return 0
  # Node backend / any frontend: generated on every GitHub run. Java-only or
  # Go-only children: only generated when --with-release is set — a release job
  # without config is broken, so the flag couples the copy (decision D3).
  if _has_node_backend || [ -n "$FRONTEND" ] || [ "$WITH_RELEASE_FLAG" = "true" ]; then
    cp "$STANDARDS_DIR/ci/templates/releaserc.json" "$PROJECT_ROOT/.releaserc.json"
    ok "Generated: .releaserc.json"
  fi
}

_has_node_backend() {
  local lang
  for lang in "${BACKEND[@]}"; do
    [ "$lang" = "node" ] && return 0
  done
  return 1
}

# The GitLab pipeline stage list; --with-saga inserts the saga-gates stage.
_gitlab_stages() { # SAGA_ENABLED → the stages block
  if [ "$1" = "true" ]; then
    printf 'stages:\n  - test\n  - lint\n  - saga-gates\n  - contract\n  - integration\n  - deploy\n  - docker'
    return 0
  fi
  printf 'stages:\n  - test\n  - lint\n  - contract\n  - integration\n  - deploy\n  - docker'
}

generate_gitlab() {
  local target="$PROJECT_ROOT/.gitlab-ci.yml"
  local registry="${REGISTRY_FLAG:-ghcr.io}"
  local saga_enabled="${WITH_SAGA_FLAG:-false}"

  if [ "$WITH_PR_REVIEW_FLAG" = "true" ]; then
    # GitHub-only feature (AC-024-04-07): warn on GitLab and emit nothing —
    # the shared pr-review workflow has no GitLab template.
    warn "PR review (--with-pr-review) is a GitHub Actions feature — nothing emitted into .gitlab-ci.yml"
  fi
  if [ "$WITH_PR_SIZE_GATE_FLAG" = "true" ] || [ "$WITH_PR_AUTOMERGE_FLAG" = "true" ]; then
    # GitHub-only feature (spec 045, AC-045-10-06): warn on GitLab and emit
    # nothing — the reusable PR gate workflows have no GitLab template.
    warn "PR size gate and auto-merge are a GitHub Actions feature — nothing emitted into .gitlab-ci.yml"
  fi

  cat > "$target" << EOF
include:
  - local: .standards/ci/gitlab/gitlab-ci.yml
EOF

  for lang in "${BACKEND[@]}"; do
    if ! _backend_has_delegator "$lang"; then
      # No ci/gitlab/backend/ci-<lang>.yml template exists yet (ADR 0006 D4).
      warn "No GitLab CI template for backend '$lang' — nothing emitted into .gitlab-ci.yml"
      continue
    fi
    echo "  - local: .standards/ci/gitlab/backend/ci-${lang}.yml" >> "$target"
  done
  if [ -n "$FRONTEND" ]; then
    # Ionic rides the Angular template until a dedicated Ionic one exists
    # (AC-033-34) — same alias as the GitHub path.
    echo "  - local: .standards/ci/gitlab/frontend/ci-$(_gitlab_frontend_wiring).yml" >> "$target"
  fi
  if [ "$WITH_RELEASE_FLAG" = "true" ]; then
    # GitLab symmetric (AC-022-03-06): include the shared release template;
    # no own ci-release.yml copy is emitted (decision D2).
    echo "  - local: .standards/ci/gitlab/shared/ci-release.yml" >> "$target"
  fi

  local stages_block
  stages_block=$(_gitlab_stages "$saga_enabled")

  cat >> "$target" << EOF

${stages_block}

variables:
  CI_REGISTRY: $registry
EOF

  _gl_backend_jobs "$target" "$saga_enabled"
  _gl_frontend_job "$target"
  _gl_release_job "$target"
  _gl_deploy_job "$target"

  ok "Generated: .gitlab-ci.yml"
  _copy_go_makefile
}

# Release job (--with-release, AC-022-03-06): extends the .semantic-release
# hidden job from the shared include; the template's own default-branch rule
# applies, so no extra rule is emitted here.
_gl_release_job() {
  local target="$1"
  [ "$WITH_RELEASE_FLAG" != "true" ] && return 0

  cat >> "$target" << EOF

release:
  extends: .semantic-release
EOF
  ok "Added release job to .gitlab-ci.yml (Semantic Release, default-branch rule)"
  info "GitLab: add a project access token with write_repository scope (Settings → CI/CD → Variables)"
}

# Production deploy job (--with-deploy): extends the per-tool deploy template.
_gl_deploy_job() {
  local target="$1"
  [ "$WITH_DEPLOY_FLAG" != "true" ] && return 0

  cat >> "$target" << EOF

include:
  - local: .standards/ci/templates/child-ci-deploy-${DEPLOY_TOOL}.yml

deploy-prod:
  extends: .${DEPLOY_TOOL}-deploy
  stage: deploy
  variables:
    SERVICE_NAME: ""
EOF
  ok "Added deploy-prod job to .gitlab-ci.yml (configure SSH_HOST, SSH_USER, SSH_PRIVATE_KEY CI/CD variables)"
  info "Deploy tool: ${DEPLOY_TOOL}. Run ./.standards/scripts/init-deploy.sh --deploy-tool ${DEPLOY_TOOL} to set up deploy config"
}

_gl_backend_jobs() {
  local target="$1"
  local saga_enabled="$2"
  local lang
  for lang in "${BACKEND[@]}"; do
    # No GitLab template exists for python/rust yet (ADR 0006 D4) — the include
    # loop above already warned; emitting extends: .<lang>-unit would point at a
    # job that does not exist.
    _backend_has_delegator "$lang" || continue
    cat >> "$target" << EOF

${lang}-unit:
  extends: .${lang}-unit
  stage: test

${lang}-lint:
  extends: .${lang}-lint
  stage: lint
EOF

    # Inject saga-gates job when --with-saga
    if [ "$saga_enabled" = "true" ]; then
      cat >> "$target" << EOF

${lang}-saga-gates:
  extends: .${lang}-saga-gates
  stage: saga-gates
EOF
    fi

    cat >> "$target" << EOF

${lang}-contract:
  extends: .${lang}-contract
  stage: contract

${lang}-integration:
  extends: .${lang}-integration
  stage: integration

${lang}-deploy:
  extends: .${lang}-deploy
  stage: deploy

${lang}-docker:
  extends: .${lang}-docker
  stage: docker
EOF
  done
}

# GitLab template/job namespace for the selected frontend. Ionic aliases to
# Angular until a dedicated Ionic template ships (AC-033-34).
_gitlab_frontend_wiring() {
  case "$FRONTEND" in
    ionic) echo "angular" ;;
    *)     echo "$FRONTEND" ;;
  esac
}

# Frontend jobs for GitLab. React Native shares the unit/lint/build jobs with
# the web frontends (the extends names interpolate through the frontend
# namespace) and only swaps the tail job: typecheck+eas instead of docker.
# Emitted in the original job order (unit, lint, typecheck, build, eas) to keep
# generated output stable.
_gl_frontend_job() {
  local target="$1"
  [ -z "$FRONTEND" ] && return 0

  local fw
  fw="$(_gitlab_frontend_wiring)"

  if [ "$FRONTEND" = "static" ]; then
    cat >> "$target" << EOF

frontend-lint:
  extends: .static-lint
  stage: lint

frontend-docker:
  extends: .static-docker
  stage: docker
EOF
    return 0
  fi

  cat >> "$target" << EOF

frontend-unit:
  extends: .${fw}-unit
  stage: test

frontend-lint:
  extends: .${fw}-lint
  stage: lint
EOF

  if [ "$FRONTEND" = "react-native" ]; then
    cat >> "$target" << EOF

frontend-typecheck:
  extends: .react-native-typecheck
  stage: test
EOF
  fi

  cat >> "$target" << EOF

frontend-build:
  extends: .${fw}-build
  stage: deploy
EOF

  if [ "$FRONTEND" = "react-native" ]; then
    cat >> "$target" << EOF

frontend-eas:
  extends: .react-native-eas
  stage: docker
EOF
  else
    cat >> "$target" << EOF

frontend-docker:
  extends: .${fw}-docker
  stage: docker
EOF
  fi
}

# ── Step 4b: Copy saga templates ─────────────────────────────────────────────
_copy_saga_templates() {
  info "Copying saga/outbox quality gate templates..."

  # Detect primary backend language for template selection
  local primary_lang="${BACKEND[0]:-}"

  case "$primary_lang" in
    java)
      # Copy ArchUnit pom fragment
      local archunit_dir="$PROJECT_ROOT/src/test/resources/archunit"
      mkdir -p "$archunit_dir"
      cp "$STANDARDS_DIR/ci/templates/archunit/pom-fragment.xml" \
         "$archunit_dir/pom-fragment.xml"
      ok "Copied: src/test/resources/archunit/pom-fragment.xml"
      warn "Add the dependency in pom-fragment.xml to your pom.xml <dependencies> block."

      # Copy Java test templates
      local test_dir="$PROJECT_ROOT/src/test/java"
      mkdir -p "$test_dir"
      cp "$STANDARDS_DIR/ci/templates/tests/SagaIntegrationTestTemplate.java" \
         "$test_dir/SagaIntegrationTestTemplate.java"
      cp "$STANDARDS_DIR/ci/templates/tests/OutboxIntegrationTestTemplate.java" \
         "$test_dir/OutboxIntegrationTestTemplate.java"
      ok "Copied: Java saga/outbox integration test templates to src/test/java/"
      ;;

    go)
      # Copy Go AST linter
      local lint_dir="$PROJECT_ROOT/tools"
      mkdir -p "$lint_dir"
      cp "$STANDARDS_DIR/ci/templates/go-saga-lint.go" \
         "$lint_dir/go-saga-lint.go"
      ok "Copied: tools/go-saga-lint.go"

      # Copy Go test templates
      local test_dir="$PROJECT_ROOT/internal"
      mkdir -p "$test_dir"
      cp "$STANDARDS_DIR/ci/templates/tests/saga_integration_test.go" \
         "$test_dir/saga_integration_test.go"
      cp "$STANDARDS_DIR/ci/templates/tests/outbox_integration_test.go" \
         "$test_dir/outbox_integration_test.go"
      ok "Copied: Go saga/outbox integration test templates to internal/"
      ;;

    node)
      # Copy ESLint saga rules plugin
      local lint_dir="$PROJECT_ROOT/src/lint"
      mkdir -p "$lint_dir"
      cp -r "$STANDARDS_DIR/ci/templates/eslint-saga-rules/" \
            "$lint_dir/eslint-saga-rules/"
      ok "Copied: src/lint/eslint-saga-rules/"
      warn "Wire eslint-saga-rules in your eslint.config.js. See src/lint/eslint-saga-rules/saga-compensation.js."

      # Copy Node test templates
      local test_dir="$PROJECT_ROOT/src/__tests__/integration"
      mkdir -p "$test_dir"
      cp "$STANDARDS_DIR/ci/templates/tests/saga.integration.test.ts" \
         "$test_dir/saga.integration.test.ts"
      cp "$STANDARDS_DIR/ci/templates/tests/outbox.integration.test.ts" \
         "$test_dir/outbox.integration.test.ts"
      ok "Copied: Node saga/outbox integration test templates to src/__tests__/integration/"
      ;;
  esac

  ok "Saga/outbox templates copied. Fill in TODO markers before running CI."
  info "Reference: docs/SAGA_PATTERN.md §CI Quality Gates, docs/OUTBOX_PATTERN.md §CI Quality Gates"
}

# Copy Makefile if Go and no existing Makefile — shared by both generators.
_copy_go_makefile() {
  local lang
  for lang in "${BACKEND[@]}"; do
    if [ "$lang" = "go" ] && [ ! -f "$PROJECT_ROOT/Makefile" ]; then
      cp "$STANDARDS_DIR/ci/templates/Makefile.go" "$PROJECT_ROOT/Makefile"
      ok "Generated: Makefile (Go template)"
    fi
  done
}

# TDD feature templates (spec 001 Track A) — ci/templates/java-feature, ci/templates/go-feature, ci/templates/js-feature
# Child repos bootstrap via: cp -r .standards/ci/templates/go-feature ./my-feature
# No hard-coded child path (/home/ etc.) — uses PROJECT_ROOT and STANDARDS_DIR only.
_note_feature_templates() {
  if [ -d "$STANDARDS_DIR/ci/templates/java-feature" ]; then
    info "TDD scaffolds available: ci/templates/java-feature, ci/templates/go-feature, ci/templates/js-feature (see docs/TESTING_TDD_GUIDE.md)"
  fi
}

# ── Step 5: Print summary ─────────────────────────────────────────────────────
print_summary() {
  echo ""
  echo "╔══════════════════════════════════════╗"
  echo "║     CI/CD Generation Complete        ║"
  echo "╚══════════════════════════════════════╝"
  echo ""
  echo "Generated files:"
  _print_generated_files
  echo ""
  echo "Next steps:"
  _print_gh_next_steps
  _print_gl_next_steps
  echo "  3. Review generated files and customize as needed"
  _print_saga_note
  _print_deploy_note
  _print_release_note
  _print_pr_review_note
  _print_pr_gate_note
  _note_feature_templates
  echo ""
}

_print_saga_note() {
  [ "${WITH_SAGA_FLAG:-}" != "true" ] && return 0
  echo ""
  echo "Saga/Outbox gate templates copied:"
  echo "  • Fill in TODO markers in the integration test templates"
  echo "  • Java: add pom-fragment.xml dependency to pom.xml"
  echo "  • Node: wire eslint-saga-rules plugin in eslint.config.js"
  echo "  • Reference: docs/SAGA_PATTERN.md §CI Quality Gates"
  echo "               docs/OUTBOX_PATTERN.md §CI Quality Gates"
}

_print_deploy_note() {
  [ "${WITH_DEPLOY_FLAG:-}" != "true" ] && return 0
  echo ""
  echo "Deployment configuration:"
  echo "  • Deploy job added to CI pipeline (tool: ${DEPLOY_TOOL})"
  echo "  • Run ./.standards/scripts/init-deploy.sh --deploy-tool ${DEPLOY_TOOL} to set up deploy config"
  echo "  • Set secrets: SSH_HOST, SSH_USER, SSH_PRIVATE_KEY, SSH_PORT"
  echo "  • Reference: docs/DEPLOYMENT.md §Production Deployment"
}

_print_release_note() {
  # Release note (AC-022-03-05): lists GH_TOKEN / the GitLab token requirement
  # without inventing a variable name the GitLab template does not use.
  [ "${WITH_RELEASE_FLAG:-}" != "true" ] && return 0
  echo ""
  echo "Release (opt-in):"
  echo "  • Release job added to CI pipeline (Semantic Release on default-branch push)"
  case $CI in
    github) echo "  • Set secret: GH_TOKEN (GitHub Actions, contents: write)" ;;
    gitlab) echo "  • Set a project access token with write_repository scope (GitLab)" ;;
    both)   echo "  • GitHub: GH_TOKEN secret; GitLab: project access token with write_repository scope" ;;
  esac
  echo "  • Reference: docs/CI_CD.md §Release Process"
}

_print_pr_review_note() {
  # PR review note (AC-024-04-06): lists the review keys with a pointer to
  # the PR review docs when the flag is set.
  [ "${WITH_PR_REVIEW_FLAG:-}" != "true" ] && return 0
  echo ""
  echo "PR review agent (opt-in):"
  echo "  • pr-review job added to ci.yml (per-PR, review + suggested fixes only)"
  echo "  • Set secret: DEEPSEEK_API_KEY (default DeepSeek provider — never commit the value)"
  echo "  • Optional: OPENCODE_API_KEY (non-DeepSeek provider override)"
  echo "  • Reference: docs/CI_CD.md §PR Review Agent"
}

_print_pr_gate_note() {
  # PR size gate + auto-merge note (spec 045, AC-045-10-09): documents the
  # setting and the one-time branch-protection prerequisite. No secret is
  # prompted — the gates run on the workflow token.
  [ "${WITH_PR_SIZE_GATE_FLAG:-}" = "true" ] || [ "${WITH_PR_AUTOMERGE_FLAG:-}" = "true" ] || return 0
  echo ""
  echo "PR size gate and auto-merge (GitHub Actions):"
  echo "  • Jobs: pr-size${WITH_PR_AUTOMERGE_FLAG:+ and review-verdict + pr-automerge}"
  echo "  • Repository variable PR_AUTOMERGE_MODE: report (default) or live (opt-in)"
  echo "  • One-time prerequisite: branch protection requires pr-size and review-verdict, and allow_auto_merge is enabled"
  echo "  • No new secret required (the gates use the workflow token)"
  echo "  • Reference: docs/CI_CD.md §PR Size Gate and Review-Gated Auto-Merge"
}

_print_generated_files() {
  [ -f .github/workflows/ci.yml ] && echo "  • .github/workflows/ci.yml (backend: ${BACKEND[*]}, frontend: ${FRONTEND:-none})"
  [ -f .github/dependabot.yml ]   && echo "  • .github/dependabot.yml"
  [ -f .gitlab-ci.yml ]           && echo "  • .gitlab-ci.yml"
  [ -f .releaserc.json ]          && echo "  • .releaserc.json"
  [ -f Makefile ]                 && echo "  • Makefile"
  true
}

# Print "     - SECRET (description)" for every secret captured above.
_print_gh_secrets() {
  while read -r name label; do
    [ -n "${!name}" ] && echo "     - $label"
  done <<'EOF'
GHCR_TOKEN GHCR_TOKEN (GitHub Container Registry token)
MAVEN_USERNAME MAVEN_USERNAME
MAVEN_PASSWORD MAVEN_PASSWORD
NPM_TOKEN NPM_TOKEN
EXPO_TOKEN EXPO_TOKEN (Expo/EAS build, merge-to-main only)
SONAR_TOKEN SONAR_TOKEN (optional)
PACT_BROKER_URL PACT_BROKER_URL (optional)
GH_TOKEN GH_TOKEN (Semantic Release, opt-in only)
DEEPSEEK_API_KEY DEEPSEEK_API_KEY (PR review agent, opt-in only)
OPENCODE_API_KEY OPENCODE_API_KEY (PR review agent, opt-in only)
EOF
  true
}

_print_gh_next_steps() {
  case $CI in
    github|both)
      echo "  1. Add repo secrets in GitHub → Settings → Secrets and variables → Actions:"
      _print_gh_secrets
      echo "  2. Push and check Actions tab"
      ;;
  esac
}

_print_gl_next_steps() {
  case $CI in
    gitlab|both)
      echo "  1. Add CI/CD variables in GitLab → Settings → CI/CD → Variables"
      echo "  2. Push and check Pipelines tab"
      ;;
  esac
}

# ── Main ──────────────────────────────────────
echo ""
echo "╔═══════════════════════════════════╗"
echo "║    🚀  CI/CD Generator           ║"
echo "║    my-engineering-standards      ║"
echo "╚═══════════════════════════════════╝"
echo ""

case $CI in
  github|both) generate_github_ci;;
esac
case $CI in
  gitlab|both) generate_gitlab;;
esac

print_summary

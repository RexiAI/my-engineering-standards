#!/bin/bash
# verify-production-deploy.sh — deploy verification evidence (spec 031, scripted
# by spec 047).
#
# Two modes:
#
#   scripts/verify-production-deploy.sh <COMMIT_SHA>
#     Post-merge production-lane check: query the Vercel API for the deployment
#     the Git integration built for the merged commit, run the health check, and
#     record the result on stdout (the CI log is the record).
#
#   scripts/verify-production-deploy.sh specs/NNN-slug
#     Stage-5c evidence mode: verify the live URL and write
#     specs/NNN-slug/40-deploy.md with the spec-031 fields — Deploy URL, Build
#     status, Health check, E2E, Verdict, and Reason for a skip. It never
#     creates a deployment: no CLI deploy command exists here (the Git
#     integration owns the build).
#
# Verdict semantics (docs/spec-pipeline/deployer.md,
# docs/spec-pipeline/post-pr-loops.md §Production deploy verification):
#   - production deployment not found for the commit -> SKIP, exit 0
#   - no Vercel project linked to the repository     -> SKIP, exit 0
#   - Vercel Git integration not connected           -> SKIP, exit 0
#   - non-frontend lane (no vercel.json / framework)  -> SKIP, exit 0, Reason
#   - missing/invalid VERCEL_TOKEN (legacy mode)      -> FAIL, exit non-zero
#   - missing deploy URL, non-2xx health, or a non-pass E2E -> FAIL, exit 1
#   - PASS requires build pass, HTTP 2xx health, and E2E pass
#
# Usage:
#   scripts/verify-production-deploy.sh [COMMIT_SHA]   (falls back to $GITHUB_SHA)
#   scripts/verify-production-deploy.sh specs/NNN-slug
#
# Environment:
#   DEPLOY_URL          live deployment URL (spec mode; required for a PASS)
#   BUILD_STATUS        pass|fail|skip (spec mode, default pass)
#   E2E_VERDICT         pass|fail|skip (spec mode; PASS requires pass)
#   VERCEL_TOKEN / VERCEL_ORG_ID / VERCEL_PROJECT_ID  legacy credential pattern
#   VERCEL_API_BASE     defaults to https://api.vercel.com
#   VERCEL_HEALTH_PATH  path appended to the deployment URL, defaults to /
#   VERCEL_HTTP_TIMEOUT curl max-time seconds, defaults to 15
#
# Exit codes:
#   0 — verified (PASS) or legitimately skipped (SKIP with reason)
#   1 — auth error, API failure, missing URL, or health/E2E failure (FAIL)
#   2 — usage error or missing tooling
set -euo pipefail

API_BASE="${VERCEL_API_BASE:-https://api.vercel.com}"

# ── helpers ──────────────────────────────────────────────────────────────────

record_skip() { echo "Result: SKIP — $*"; exit 0; }
record_fail() { echo "Result: FAIL — $*" >&2; exit 1; }

http_get() { # http_get <url> <body-file> — echo the HTTP status code (000 on transport error)
  local url="$1" out="$2" code auth=()
  [ -n "${VERCEL_TOKEN:-}" ] && auth=(-H "Authorization: Bearer $VERCEL_TOKEN")
  code="$(curl -sS --max-time "${VERCEL_HTTP_TIMEOUT:-15}" -o "$out" -w '%{http_code}' \
    ${auth[@]+"${auth[@]}"} "$url" || printf '000')"
  printf '%s' "$code"
}

team_suffix() { # team_suffix <first-separator> — teamId query when VERCEL_ORG_ID is set
  if [ -n "${VERCEL_ORG_ID:-}" ]; then printf '%steamId=%s' "$1" "$VERCEL_ORG_ID"; fi
}

is_2xx() { case "$1" in 2[0-9][0-9]) return 0 ;; *) return 1 ;; esac; }

# frontend_repo <root> — the same deterministic signals the audit-trail gate uses.
frontend_repo() {
  local root="$1"
  [ -f "$root/vercel.json" ] && return 0
  if [ -f "$root/package.json" ]; then
    grep -qE '"(next|react|@angular/core|@ionic/angular)"[[:space:]]*:' "$root/package.json" && return 0
  fi
  return 1
}

# write_artifact <path> <url> <build> <health> <e2e> <verdict> [reason]
write_artifact() {
  local path="$1" url="$2" build="$3" health="$4" e2e="$5" verdict="$6" reason="${7:-}"
  mkdir -p "$(dirname "$path")"
  {
    printf '# Deploy evidence\n\n'
    printf 'Deploy URL: %s\n' "${url:-none}"
    printf 'Build status: %s\n' "$build"
    printf 'Health check: %s\n' "$health"
    printf 'E2E: %s\n' "$e2e"
    printf 'Verdict: %s\n' "$verdict"
    [ -z "$reason" ] || printf 'Reason: %s\n' "$reason"
    printf 'Checked at: %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  } > "$path"
}

# spec_mode <spec-dir> — stage-5c evidence mode. Never invokes a deploy command.
spec_mode() {
  local spec_dir="$1" slug root artifact url health_code build e2e health
  slug="$(basename "$spec_dir")"
  root="$(cd "$(dirname "$(dirname "$spec_dir")")" && pwd)"
  artifact="$spec_dir/40-deploy.md"

  if ! frontend_repo "$root"; then
    write_artifact "$artifact" "" "skip" "skip" "skip" "SKIPPED" \
      "Non-frontend repo — deploy verification not applicable"
    echo "Result: SKIPPED — Non-frontend repo — deploy verification not applicable"
    exit 0
  fi

  url="${DEPLOY_URL:-}"
  build="${BUILD_STATUS:-pass}"
  e2e="${E2E_VERDICT:-not run}"

  if [ -z "$url" ]; then
    write_artifact "$artifact" "" "$build" "not run" "$e2e" "FAIL" "missing deploy URL"
    record_fail "missing deploy URL — a deployment is never created by this script"
  fi

  if [ "$build" != "pass" ]; then
    write_artifact "$artifact" "$url" "$build" "not run" "$e2e" "FAIL" "build status is $build"
    record_fail "build status is $build"
  fi

  local health_body
  health_body="$(mktemp)"
  health_code="$(http_get "$url${VERCEL_HEALTH_PATH:-/}" "$health_body")"
  rm -f "$health_body"
  if is_2xx "$health_code"; then
    health="pass (HTTP $health_code)"
  else
    health="fail (HTTP $health_code)"
    write_artifact "$artifact" "$url" "$build" "$health" "$e2e" "FAIL" \
      "health check returned $health_code (expected 2xx)"
    record_fail "health check against $url returned $health_code (expected 2xx)"
  fi

  if [ "$e2e" != "pass" ]; then
    write_artifact "$artifact" "$url" "$build" "$health" "$e2e" "FAIL" "E2E verdict is $e2e"
    record_fail "E2E verdict is $e2e — PASS requires an E2E pass"
  fi

  write_artifact "$artifact" "$url" "$build" "$health" "$e2e" "PASS"
  echo "Result: PASS — $slug deployment $url health check HTTP $health_code, E2E pass"
  exit 0
}

# ── mode dispatch ────────────────────────────────────────────────────────────

if [ -n "${1:-}" ] && [ -d "$1" ]; then
  for tool in curl; do
    command -v "$tool" >/dev/null 2>&1 || { echo "ERROR: $tool is required" >&2; exit 2; }
  done
  spec_mode "$1"
fi

# ── legacy post-merge mode ───────────────────────────────────────────────────

for tool in curl jq; do
  command -v "$tool" >/dev/null 2>&1 || { echo "ERROR: $tool is required" >&2; exit 2; }
done

SHA="${1:-${GITHUB_SHA:-}}"
[ -n "$SHA" ] || { echo "Usage: verify-production-deploy.sh [COMMIT_SHA] (or set GITHUB_SHA)" >&2; exit 2; }

# A missing token is a configuration defect (AC-031-40), checked before any
# skip-detection so it can never degrade into a silent skip.
[ -n "${VERCEL_TOKEN:-}" ] || \
  record_fail "authentication error: VERCEL_TOKEN is missing — configure the credential, this is not a skip"

# No project id at all: the repository has no Vercel lane linked (AC-031-39).
[ -n "${VERCEL_PROJECT_ID:-}" ] || \
  record_skip "No Vercel project linked to this repository"

WORK="$(mktemp -d)"; trap 'rm -rf "$WORK"' EXIT

# ── project lookup: linked? git-connected? authenticated? ────────────────────
proj_url="$API_BASE/v9/projects/$VERCEL_PROJECT_ID$(team_suffix '?')"
proj_code="$(http_get "$proj_url" "$WORK/project.json")"
case "$proj_code" in
  401|403) record_fail "authentication error: the Vercel API rejected VERCEL_TOKEN (HTTP $proj_code)" ;;
  404) record_skip "No Vercel project linked to this repository" ;;
esac
is_2xx "$proj_code" || record_fail "Vercel API error querying the project (HTTP $proj_code)"

if ! jq -e '.repository and (.repository | length > 0)' "$WORK/project.json" >/dev/null 2>&1; then
  record_skip "Vercel Git integration not connected"
fi

# ── production deployment for the merged commit ──────────────────────────────
dep_url="$API_BASE/v6/deployments?pid=$VERCEL_PROJECT_ID&target=production&limit=100$(team_suffix '&')"
dep_code="$(http_get "$dep_url" "$WORK/deployments.json")"
is_2xx "$dep_code" || record_fail "Vercel API error listing deployments (HTTP $dep_code)"

DPL_URL="$(jq -r --arg sha "$SHA" \
  '[.deployments[]? | select(.meta.githubCommitSha == $sha)] | .[0].url // empty' \
  "$WORK/deployments.json")"
[ -n "$DPL_URL" ] || record_skip "Production deployment not found for commit $SHA"

# ── health check + record ────────────────────────────────────────────────────
health_code="$(http_get "https://$DPL_URL${VERCEL_HEALTH_PATH:-/}" "$WORK/health.html")"
is_2xx "$health_code" || \
  record_fail "health check against https://$DPL_URL returned $health_code (expected 2xx)"

echo "Result: PASS — commit $SHA production deployment https://$DPL_URL health check HTTP $health_code at: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
exit 0

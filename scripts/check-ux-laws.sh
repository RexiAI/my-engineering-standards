#!/usr/bin/env bash
# check-ux-laws.sh — Mechanical Laws-of-UX hygiene gate for frontend CSS/JSX/TSX
# files (spec 058). Complements check-code-principles.sh (which only checks CSS
# file size) with concrete usability checks:
#   - Fitts's Law (FAIL): `@media (min-width: ...)` resetting `min-height: 0`
#     without `(pointer: fine)` shrinks touch targets on touch tablets.
#   - Jakob's Law (WARN): `<footer>` with a `<ul>` of links (`<a `) and no `<nav`.
#   - Hick/Miller's Law (WARN): `<form>` file declaring >5 form inputs/selects/
#     textareas in one component without progressive disclosure.
#
# Usage:
#   scripts/check-ux-laws.sh [SOURCE_DIR]
#   scripts/check-ux-laws.sh --selftest
set -euo pipefail

RED='\033[0;31m'
YELLOW='\033[1;33m'
GREEN='\033[0;32m'
NC='\033[0m'

FAILS=0
WARNS=0

fail() { echo -e "${RED}FAIL${NC} $*"; FAILS=$((FAILS + 1)); }
warn() { echo -e "${YELLOW}WARN${NC} $*"; WARNS=$((WARNS + 1)); }
pass() { echo -e "${GREEN}PASS${NC} $*"; }

find_frontend_files() {
  local dir="$1" ext="$2"
  find "$dir" \
    \( -name node_modules -o -name dist -o -name build -o -name .git -o -name .standards -o -name __tests__ -o -name tests -o -name specs -o -name docs \) -prune \
    -o -type f -name "*.${ext}" -print 2>/dev/null | sort || true
}

check_css_fitts() {
  local file="$1" hits
  hits="$(awk '
    /@media[^{]*min-width/ { in_mq=1; has_fine=($0 ~ /pointer:[[:space:]]*fine/); depth=0 }
    in_mq {
      for (i=1; i<=length($0); i++) {
        c = substr($0, i, 1)
        if (c == "{") depth++
        else if (c == "}") { depth--; if (depth <= 0) in_mq=0 }
      }
      if (!has_fine && $0 ~ /min-height:[[:space:]]*0([^0-9]|$)/) {
        printf "%s:%d\n", FILENAME, NR
      }
    }
  ' "$file")"
  if [ -n "$hits" ]; then
    while IFS= read -r loc; do
      fail "Fitts's Law (touch targets): min-height: 0 inside @media (min-width) without (pointer: fine) at $loc"
    done <<< "$hits"
  fi
}

check_jsx_ux() {
  local file="$1"
  if grep -q '<footer' "$file" && grep -q '<ul' "$file" && grep -q '<a ' "$file" && ! grep -q '<nav' "$file"; then
    warn "Jakob's Law / a11y: <footer> link list without <nav aria-label=...> in $file"
  fi
  if grep -q '<form' "$file"; then
    local controls
    controls="$(grep -oE '<(input|select|textarea)\b' "$file" | wc -l | tr -d ' ')"
    if [ "$controls" -gt 5 ]; then
      warn "Hick/Miller's Law: <form> renders $controls controls in one component (consider progressive disclosure) in $file"
    fi
  fi
}

scan_dir() {
  local dir="$1" css_files jsx_files f
  FAILS=0
  WARNS=0
  css_files="$(find_frontend_files "$dir" css)"
  jsx_files="$(printf '%s\n%s\n' "$(find_frontend_files "$dir" tsx)" "$(find_frontend_files "$dir" jsx)" | sed '/^$/d')"
  if [ -z "$css_files" ] && [ -z "$jsx_files" ]; then
    pass "UX-laws check: no frontend CSS/JSX/TSX files under $dir — nothing to scan."
    return 0
  fi
  while IFS= read -r f; do [ -n "$f" ] && check_css_fitts "$f"; done <<< "$css_files"
  while IFS= read -r f; do [ -n "$f" ] && check_jsx_ux "$f"; done <<< "$jsx_files"
  if [ "$FAILS" -gt 0 ]; then
    echo -e "${RED}✘ UX-laws check: $FAILS FAIL(s), $WARNS WARN(s).${NC}"
    return 1
  fi
  echo -e "${GREEN}✔ UX-laws check: 0 FAIL(s), $WARNS WARN(s).${NC}"
  return 0
}

selftest() {
  local tmp
  tmp="$(mktemp -d)"
  trap 'rm -rf "$tmp"' RETURN
  mkdir -p "$tmp/bad" "$tmp/good" "$tmp/warn"
  printf '@media (min-width: 768px) {\n  .footer a { min-height: 0; }\n}\n' > "$tmp/bad/a.css"
  printf '@media (hover: hover) and (pointer: fine) and (min-width: 768px) {\n  .footer a { min-height: 0; }\n}\n' > "$tmp/good/a.css"
  printf 'export function F(){ return <footer><ul><li><a href="/p">P</a></li></ul></footer> }\n' > "$tmp/warn/F.tsx"
  printf 'export function G(){ return <form><input /><input /><input /><input /><input /><input /></form> }\n' > "$tmp/warn/G.tsx"

  if scan_dir "$tmp/bad" >/dev/null; then echo "SELFTEST FAIL: bad CSS should fail" >&2; return 1; fi
  if ! scan_dir "$tmp/good" >/dev/null; then echo "SELFTEST FAIL: good CSS should pass" >&2; return 1; fi
  local out
  out="$(scan_dir "$tmp/warn")" || { echo "SELFTEST FAIL: warn-only TSX should exit 0" >&2; return 1; }
  echo "$out" | grep -q "Jakob's Law" || { echo "SELFTEST FAIL: missing Jakob WARN" >&2; return 1; }
  echo "$out" | grep -q "Hick/Miller's Law" || { echo "SELFTEST FAIL: missing Hick/Miller WARN" >&2; return 1; }
  echo -e "${GREEN}✔ UX-laws selftest passed.${NC}"
}

case "${1:-.}" in
  --selftest) selftest ;;
  *) scan_dir "${1:-.}" ;;
esac

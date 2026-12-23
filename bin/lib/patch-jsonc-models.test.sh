#!/usr/bin/env bash
# bin/lib/patch-jsonc-models.test.sh — unit tests for the JSONC patcher.
# Direct-execution: bin/lib/patch-jsonc-models.test.sh  (or via bin/test)
set -uo pipefail
HERE="$(cd "$(dirname "$0")/../.." && pwd)"

if [ -z "${NO_COLOR:-}" ] && [ -t 1 ]; then
  C_GRN=$'\033[32m'; C_RED=$'\033[31m'; C_RST=$'\033[0m'
else C_GRN=; C_RED=; C_RST=; fi
pass=0; fail=0
check() { # desc expected actual
  if [ "$2" = "$3" ]; then printf '%s %s\n' "${C_GRN}[PASS]${C_RST}" "$1"; pass=$((pass+1))
  else printf '%s %s\n  expected: %q\n  actual:   %q\n' "${C_RED}[FAIL]${C_RST}" "$1" "$2" "$3"; fail=$((fail+1)); fi
}

TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
MJS="$HERE/bin/lib/patch-jsonc-models.mjs"

# ── mjs set/get (opencode JSONC, comment-safe) ───────────────────────────────
cat > "$TMP/oc.jsonc" <<'EOF'
{
  // keep this comment
  "model": "lmstudio/old",
  "provider": {
    "lmstudio": {
      "options": { "baseURL": "http://old/v1" },
      "models": { "a": { "name": "A" } }
    },
    "mlx": { "options": { "baseURL": "http://mlx" } }
  }
}
EOF
check "mjs: get scalar" "http://old/v1" "$(node "$MJS" get "$TMP/oc.jsonc" provider.lmstudio.options.baseURL)"
node "$MJS" set "$TMP/oc.jsonc" \
  provider.lmstudio.options.baseURL '"http://new/v1"' \
  provider.lmstudio.options.apiKey  '"lm-studio"' \
  model '"lmstudio/new"' > "$TMP/oc2.jsonc"
check "mjs: baseURL replaced" "http://new/v1" "$(node "$MJS" get "$TMP/oc2.jsonc" provider.lmstudio.options.baseURL)"
check "mjs: apiKey inserted" "lm-studio" "$(node "$MJS" get "$TMP/oc2.jsonc" provider.lmstudio.options.apiKey)"
check "mjs: top-level model replaced" "lmstudio/new" "$(node "$MJS" get "$TMP/oc2.jsonc" model)"
check "mjs: comment preserved" "1" "$(grep -c 'keep this comment' "$TMP/oc2.jsonc")"
check "mjs: other provider untouched" "1" "$(grep -c 'http://mlx' "$TMP/oc2.jsonc")"
check "mjs: models block untouched" "1" "$(grep -c '"name": "A"' "$TMP/oc2.jsonc")"
# idempotent set
node "$MJS" set "$TMP/oc2.jsonc" provider.lmstudio.options.baseURL '"http://new/v1"' > "$TMP/oc3.jsonc"
check "mjs: set idempotent" "$(cat "$TMP/oc2.jsonc")" "$(cat "$TMP/oc3.jsonc")"

echo
echo "passed=$pass failed=$fail"
[ "$fail" -eq 0 ]

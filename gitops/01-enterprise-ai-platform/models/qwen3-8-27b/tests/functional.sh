#!/usr/bin/env bash
# Prove that the gateway rejects callers without permission and that the model answers the check account.
# Usage: functional.sh
# Side effects: requests two tokens that expire after 10 minutes and sends one short prompt with synthetic text. Needs a running GPU.
# Exit codes: 0 passed, 1 failed.
set -euo pipefail
# shellcheck source=../../../../../deployment/scripts/components.sh
source "$(dirname "${BASH_SOURCE[0]}")/../../../../../deployment/scripts/components.sh"
guard
GATEWAY=openshift-ai-inference-openshift-ai-inference
path=/private-models/qwen3-8-27b/v1/chat/completions
request='{"model": "qwen3-8-27b", "max_tokens": 200, "messages": [{"role": "user", "content": "Answer with the single word ready."}]}'
CALL_SECONDS=120
# token <service account>: write its header to a protected file, not to a command line.
token() { { printf 'Authorization: Bearer '; oc --request-timeout=15s create token "$1" -n private-models --duration=10m; } >"$work/$1" 2>"$work/error" || stop FAIL "No token for $1" "Check permissions, then rerun."; }
token model-checks
token default
echo 'Authorization: Bearer invalid' >"$work/invalid"
forward openshift-ingress "service/$GATEWAY" 443 || stop FAIL "The inference gateway could not be reached" "Run validate.sh --component platform-maas-operators."
# expect <code> <token file or ""> <finding>
expect() {
    local code
    code=$(call_service openshift-ingress "$GATEWAY" "$path" "$2" --request POST --header "Content-Type: application/json" --data "$request") || code=none
    [[ $code == "$1" ]] || stop FAIL "Expected status $1 and got $code: $3" "If a caller without permission got in, run deployment/scripts/gpu.sh pause first. Then inspect the AuthPolicy in openshift-ingress."
    report PASS "$3"
}
expect 401 "" "The gateway rejects a caller without a token"
expect 401 "$work/invalid" "The gateway rejects an invalid token"
expect 403 "$work/default" "The gateway rejects an account without permission for this model"
expect 200 "$work/model-checks" "The model answers the check account"
jq -e '.choices[0].message | ((.content // "") + (.reasoning_content // "") + (.reasoning // "")) | length > 0' "$work/answer" >/dev/null || stop FAIL "The answer has no text" "Inspect the log of the model."
report PASS "The answer contains text, $(jq -r '.usage.completion_tokens' "$work/answer") tokens"
finish

#!/usr/bin/env bash
# Functional test of platform-maas. Run it with: ./deployment/deploy.sh test --component platform-maas
# Prove the shared rules of Models-as-a-Service from outside the cluster: authentication, authorization, quotas, throttling and usage attribution.
# Side effects: creates two API keys that expire after 10 minutes, revokes both, and sends a few short prompts with synthetic text.
#   Uses up the small budget of the check account once and waits until it is available again, about two minutes in all. Needs a running GPU.
test_platform_maas() {
    CALL_SECONDS=120
    account_token model-checks
    echo 'Authorization: Bearer invalid' >"$work/invalid"
    open_maas
    # chat <header file or ""> <prompt>: a short answer. Prints the status code and leaves the answer in $work/answer.
    chat() {
        jq -nc --arg text "$2" '{model: "qwen3-8-27b", max_tokens: 16, messages: [{role: "user", content: $text}]}' >"$work/request"
        call_maas /private-models/qwen3-8-27b/v1/chat/completions "$1" --request POST --header "Content-Type: application/json" --data "@$work/request" || echo none
    }
    # tokens: what Prometheus has counted for the check account and this model. Nothing counted yet is 0.
    { printf 'Authorization: Bearer '; oc whoami --show-token; } >"$work/admin"
    tokens() {
        local code
        code=$(call_service openshift-monitoring thanos-querier /api/v1/query "$work/admin" --get --data-urlencode \
            'query=sum(max by (pod, subscription, model) ({__name__=~"authorized_hits(_total)?", subscription=~"(.*/)?'"$CHECKS"'", model=~"(.*/)?qwen3-8-27b"}))') || code=none
        [[ $code == 200 ]] && jq -re '.data.result[0].value[1] // "0"' "$work/answer"
    }
    forward openshift-monitoring service/thanos-querier 9091 && before=$(tokens) || stop FAIL "The metrics of the cluster could not be read" "Inspect: oc get pods -n openshift-monitoring"

    code=$(chat "" ready)
    [[ $code == 401 ]] || stop FAIL "A caller without a key got $code instead of 401" "Inspect: oc describe authpolicy maas-gateway-auth -n openshift-ingress"
    code=$(chat "$work/invalid" ready)
    [[ $code == 401 ]] || stop FAIL "A caller with an invalid key got $code instead of 401" "Inspect: oc describe authpolicy maas-gateway-auth -n openshift-ingress"
    report PASS "Models-as-a-Service refuses a missing and an invalid key"
    code=$(request_key evaluators) || code=none
    [[ $code == 400 ]] && jq -e '.code == "invalid_subscription"' "$work/answer" >/dev/null || stop FAIL "The check account got $code for a key to the subscription of the evaluators" "Compare the owners of the subscriptions with Git."
    report PASS "An account gets no key for a subscription of others"

    create_key revoked
    revoke_key "$key_id"
    create_key key
    # The limit holds from the next request on, so one long prompt is answered and uses up the budget of 3,000 tokens.
    code=$(chat "$work/key" "Answer with the single word ready. Ignore this: $(printf 'word %.0s' {1..3500})")
    [[ $code == 200 ]] && used=$(jq -re '.usage.total_tokens' "$work/answer") || stop FAIL "The check account got $code instead of an answer" "Run: ./deployment/deploy.sh test --component platform-model-qwen3-8-27b"
    ((used > 3000)) || stop FAIL "The prompt used $used tokens, too few to reach the limit" "Compare it with platform-checks-subscription.yaml."
    throttled() { [[ $(chat "$work/key" ready) == 429 ]]; }
    WAIT_SECONDS=30 wait_for throttled || stop FAIL "The limit did not stop the next requests" "Inspect: oc describe tokenratelimitpolicy -n private-models"
    report PASS "After $used tokens the next request is refused with 429"
    answered() { [[ $(chat "$work/key" ready) == 200 ]]; }
    WAIT_SECONDS=90 wait_for answered || stop FAIL "The budget did not come back within 90 seconds" "Inspect: oc logs deployment/limitador-limitador -n kuadrant-system"
    report PASS "The same key works again after the window of one minute"

    # The gateway remembers a valid key for up to a minute.
    refused() { [[ $(chat "$work/revoked" ready) =~ ^40[13]$ ]]; }
    WAIT_SECONDS=90 wait_for refused || stop FAIL "A revoked key still works" "Inspect: oc logs deployment/maas-api -n redhat-ai-gateway-infra"
    report PASS "A revoked key is refused"
    counted() { after=$(tokens) && jq -ne --argjson before "$before" --argjson after "$after" --argjson used "$used" '$after - $before >= $used' >/dev/null; }
    WAIT_SECONDS=120 wait_for counted || stop FAIL "Prometheus did not count the $used tokens for the subscription $CHECKS" "Query authorized_hits_total under Observe, Metrics."
    report PASS "Prometheus attributes the tokens to the subscription and the model"
    revoke_key "$key_id"
    completed
}

#!/usr/bin/env bash
# Functional test of platform-external-models. Run it with: ./deployment/deploy.sh test --component platform-external-models
# Prove from outside the cluster that the external model answers its audience only, and that its tokens are reported.
# Side effects: requests two tokens and two API keys that expire after 10 minutes, and revokes the keys.
#   Sends one short harmless prompt to OpenAI, which costs a fraction of a cent, but only if somebody named this component. The gateway refuses all others.
test_platform_external_models() {
    CALL_SECONDS=60
    account_token model-checks
    account_token default
    echo 'Authorization: Bearer invalid' >"$work/invalid"
    open_maas
    # chat <header file or "">: a short answer. The model accepts max_completion_tokens only.
    chat() {
        call_maas /external-models/gpt-6-luna/v1/chat/completions "$1" --request POST --header "Content-Type: application/json" \
            --data '{"model": "gpt-6-luna", "max_completion_tokens": 32, "reasoning_effort": "none", "messages": [{"role": "user", "content": "Answer with the single word ready."}]}' || echo none
    }
    for caller in "" "$work/invalid"; do
        code=$(chat "$caller")
        [[ $code == 401 ]] || stop FAIL "A caller without a valid key got $code instead of 401" "Inspect: oc describe authpolicy maas-gateway-auth -n openshift-ingress"
    done
    code=$(chat "$work/default")
    [[ $code == 403 ]] || stop FAIL "An account outside the audience got $code instead of 403" "Compare the policies with Git."
    code=$(call_maas /v1/models "$work/default") || code=none
    [[ $code == 200 ]] && jq -e '(.data | type) == "array" and all(.data[]; .id | test("gpt-6-luna") | not)' "$work/answer" >/dev/null ||
        stop FAIL "An account outside the audience sees the model or got no valid list (status $code)" "Compare the policies with Git."
    report PASS "Nobody outside the audience sees the model or gets an answer"

    # The other subscription belongs to Qwen. MaaS issues no key for it while that model is paused, so this refusal stays unproven until then.
    state=$(read_resource MaaSSubscription.v1alpha1.maas.opendatahub.io "$CHECKS" "$MAAS_NS" | jq -r 'first(.status.conditions[]? | select(.type == "Ready") | .status) // "none"') || state=unreadable
    if [[ $state == True ]]; then
        create_key other
        other=$key_id
        code=$(chat "$work/other")
        revoke_key "$other"
        [[ $code == 403 ]] || stop FAIL "A key of a subscription without the model got $code instead of 403" "Compare the subscriptions with Git."
        report PASS "A key of a subscription without the model is refused"
    else report PENDING "Not shown: the refusal of a key of a subscription without the model" "Repeat this test while Qwen runs."; fi

    # OpenAI bills the rest, so a test of the whole stage ends here.
    [[ ${1:-} != --unasked ]] || stop PENDING "Not shown: an answer of the external model, because it costs money" "Run: ./deployment/deploy.sh test --component platform-external-models"
    code=$(request_key external-evaluators) || code=none
    [[ $code == 201 ]] && key_id=$(jq -re .id "$work/answer") && jq -re '"Authorization: Bearer \(.key | strings)"' "$work/answer" >"$work/key" || stop FAIL "The check account got no API key (status $code)" "Inspect: oc get maassubscriptions -n $MAAS_NS"
    rm -f "$work/answer"
    code=$(chat "$work/key")
    [[ $code == 200 ]] && jq -e '.usage.total_tokens > 0 and (.choices[0].message.content | length > 0)' "$work/answer" >/dev/null ||
        stop FAIL "The external model got $code instead of an answer" "Inspect: oc describe externalmodel gpt-6-luna -n external-models. A 401 or 429 can come from OpenAI."
    report PASS "The check account gets an answer from OpenAI, which reports $(jq -r .usage.total_tokens "$work/answer") tokens"
    revoke_key "$key_id"
    completed
}

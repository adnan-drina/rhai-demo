#!/usr/bin/env bash
# Functional test of platform-external-models. Run it with: ./deployment/deploy.sh test --component platform-external-models
# Prove from outside the cluster that each external model answers its audience only, and that its tokens are reported.
# Side effects: requests two tokens and two API keys that expire after 10 minutes, and revokes the keys at every end.
#   Sends one short harmless prompt to each provider, which costs less than a cent in all, but only if somebody named this component. The gateway refuses all others.
test_platform_external_models() {
    CALL_SECONDS=60 key_id=""
    undo() { [[ -z $key_id ]] || revoke_key "$key_id"; }
    account_token model-checks
    account_token default
    echo 'Authorization: Bearer invalid' >"$work/invalid"
    open_maas
    models=$(desired platform-external-models | jq -r 'select(.kind == "ExternalModel") | .metadata.name')
    # name <model>: what a caller writes into the request. It differs if the provider uses a name that Kubernetes does not allow, and only the address for all models takes such a name.
    name() { desired platform-external-models | jq -r --arg model "$1" 'select(.kind == "ExternalModel" and .metadata.name == $model) | .spec.modelName // $model'; }
    # chat <model> <header file or "">: a short answer. GPT-6 Luna accepts max_completion_tokens only, and Nemotron needs room to think before it answers.
    chat() {
        local limit='"max_tokens": 32'
        case "$1" in gpt-*) limit='"max_completion_tokens": 32, "reasoning_effort": "none"' ;; nemotron-*) limit='"max_tokens": 512' ;; esac
        call_maas /v1/chat/completions "$2" --request POST --header "Content-Type: application/json" \
            --data '{"model": "'"$(name "$1")"'", '"$limit"', "messages": [{"role": "user", "content": "Answer with the single word ready."}]}' || echo none
    }
    for model in $models; do
        for caller in "" "$work/invalid"; do
            code=$(chat "$model" "$caller")
            [[ $code == 401 ]] || stop FAIL "A caller without a valid key got $code instead of 401 from $model" "Inspect: oc describe authpolicy maas-gateway-auth -n openshift-ingress"
        done
        code=$(chat "$model" "$work/default")
        [[ $code == 403 ]] || stop FAIL "An account outside the audience got $code instead of 403 from $model" "Compare the policies with Git."
    done
    code=$(call_maas /v1/models "$work/default") || code=none
    [[ $code == 200 ]] && jq -e --arg models "$models" '(.data | type) == "array" and all(.data[].id; . as $id | all($models | split("\n")[]; . as $name | $id | contains($name) | not))' "$work/answer" >/dev/null ||
        stop FAIL "An account outside the audience sees an external model or got no valid list (status $code)" "Compare the policies with Git."
    report PASS "Nobody outside the audience sees an external model or gets an answer"

    # The other subscription belongs to Qwen. MaaS issues no key for it while that model is paused, so this refusal stays unproven until then.
    state=$(read_resource MaaSSubscription.v1alpha1.maas.opendatahub.io "$CHECKS" "$MAAS_NS" | jq -r 'first(.status.conditions[]? | select(.type == "Ready") | .status) // "none"') || state=unreadable
    if [[ $state == True ]]; then
        create_key other
        refused=""
        for model in $models; do refused="$refused $(chat "$model" "$work/other")"; done
        revoke_key "$key_id"
        [[ $refused =~ ^(\ 403)+$ ]] || stop FAIL "A key of a subscription for Qwen only got$refused instead of 403 for each external model" "Compare the subscriptions with Git."
        report PASS "A key of a subscription for Qwen only is refused by every external model"
    else report PENDING "Not shown: the refusal of a key of a subscription for Qwen only" "Repeat this test while Qwen runs."; fi

    # The providers charge for the rest, so a test of the whole stage ends here.
    [[ ${1:-} != --unasked ]] || stop PENDING "Not shown: an answer of an external model, because it costs money" "Run: ./deployment/deploy.sh test --component platform-external-models"
    code=$(request_key external-evaluators) || code=none
    [[ $code == 201 ]] && key_id=$(jq -re .id "$work/answer") && jq -re '"Authorization: Bearer \(.key | strings)"' "$work/answer" >"$work/key" || stop FAIL "The check account got no API key (status $code)" "Inspect: oc get maassubscriptions -n $MAAS_NS"
    rm -f "$work/answer"
    # One provider can be down or refuse its key without a fault of the others.
    for model in $models; do
        code=$(chat "$model" "$work/key")
        if [[ $code == 200 ]] && jq -e '.usage.total_tokens > 0 and (.choices[0].message.content | length > 0)' "$work/answer" >/dev/null; then
            report PASS "The check account gets an answer from $model, which reports $(jq -r .usage.total_tokens "$work/answer") tokens"
        else report FAIL "$model got $code instead of an answer" "Inspect: oc describe externalmodel $model -n external-models. A 400, 401, 429 or 503 can come from the provider."; fi
    done
    completed
}

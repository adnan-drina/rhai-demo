#!/usr/bin/env bash
# Functional test of platform-model-publication. Run it with: ./deployment/deploy.sh test --component platform-model-publication
# Prove from outside the cluster that the published model answers its audience only, on the one endpoint whose tokens are counted, and that the former way in is closed.
# Side effects: requests two tokens and one API key that expire after 10 minutes, revokes the key at every end, and sends a few short prompts with synthetic text. Needs a running GPU.
test_platform_model_publication() {
    CALL_SECONDS=120 key_id=""
    undo() { [[ -z $key_id ]] || revoke_key "$key_id"; }
    account_token model-checks
    account_token default
    open_maas
    create_key key
    # send <path> <header file> <model>: one short request. Prints the status code.
    send() {
        jq -nc --arg model "$3" '{model: $model, max_tokens: 16, prompt: "ready", input: "ready", messages: [{role: "user", content: "ready"}]}' >"$work/request"
        call_maas "$1" "$2" --request POST --header "Content-Type: application/json" --data "@$work/request" || echo none
    }
    code=$(call_maas /v1/models "$work/key") || code=none
    model=$(jq -r '[.data[]?.id | select(test("(^|/)qwen3-8-27b$"))] | if length == 1 then .[0] else "" end' "$work/answer") || model=""
    [[ $code == 200 && -n $model ]] || stop FAIL "The check account does not find the model exactly once (status $code)" "Inspect: oc describe maasmodelref qwen3-8-27b -n private-models"
    code=$(send /v1/chat/completions "$work/key" "$model")
    [[ $code == 200 ]] && jq -e '.usage.total_tokens > 0' "$work/answer" >/dev/null || stop FAIL "The published name of the model got $code instead of a counted answer" "Inspect: oc describe httproute -n private-models"
    report PASS "The check account finds the model and reaches it under its published name"

    code=$(send /private-models/qwen3-8-27b/v1/chat/completions "$work/default" qwen3-8-27b)
    [[ $code == 403 ]] || stop FAIL "An account outside the audience got $code instead of 403" "If it got an answer, run ./deployment/deploy.sh gpu pause first. Then compare the policies with Git."
    code=$(call_maas /v1/models "$work/default") || code=none
    # Only a valid list without the model counts as proof. A failed request says nothing about access.
    [[ $code == 200 ]] && jq -e '(.data | type) == "array" and all(.data[]; (.id | type) == "string")' "$work/answer" >/dev/null ||
        stop FAIL "An account outside the audience got no valid list of models (status $code)" "Inspect: oc logs deployment/maas-api -n redhat-ai-gateway-infra"
    jq -e 'all(.data[]; .id | test("qwen3-8-27b") | not)' "$work/answer" >/dev/null || stop FAIL "An account outside the audience sees the model" "Compare the policies with Git."
    report PASS "An account outside the audience neither sees the model nor gets an answer"

    # The model serves these as well, but nobody counts their tokens. No route leads there, so the gateway itself answers 404 without a text.
    for path in /v1/responses /v1/messages /v1/messages/count_tokens /v1/completions /v1/chat/completions/batch /invocations /tokenize; do
        for at in "/private-models/qwen3-8-27b$path qwen3-8-27b" "/publishers/private-models/models/qwen3-8-27b$path $model" "$path $model"; do
            code=$(rm -f "$work/answer"; send "${at% *}" "$work/key" "${at##* }")
            [[ $code == 403 || ($code == 404 && ! -s $work/answer) ]] || stop FAIL "The endpoint ${at% *} got $code, although nobody counts its tokens" "Compare the rules of the route with gateway.yaml: oc get httproute -n private-models -o yaml"
        done
    done
    report PASS "No other endpoint of the model can be reached, whichever way a caller addresses it"
    code=$(call_maas /private-models/qwen3-8-27b/health "$work/key") || code=none
    [[ $code == 200 ]] || stop FAIL "The health of the model got $code instead of 200" "Compare the rules of the route with gateway.yaml: oc get httproute -n private-models -o yaml"
    code=$(rm -f "$work/answer"; call_maas /private-models/qwen3-8-27b/metrics "$work/key") || code=none
    [[ $code == 404 && ! -s $work/answer ]] || stop FAIL "The metrics of the model got $code instead of 404" "Compare the rules of the route with gateway.yaml: oc get httproute -n private-models -o yaml"
    report PASS "A caller can read the health of the model, but not its metrics"

    forward openshift-ingress service/openshift-ai-inference-openshift-ai-inference 443 || stop FAIL "The former gateway could not be reached" "Run: ./deployment/deploy.sh validate --component platform-maas-operators"
    code=$(call_service openshift-ingress openshift-ai-inference-openshift-ai-inference /private-models/qwen3-8-27b/v1/chat/completions "$work/model-checks" \
        --request POST --header "Content-Type: application/json" --data '{"model": "qwen3-8-27b", "max_tokens": 16, "messages": [{"role": "user", "content": "ready"}]}') || code=none
    [[ $code == 404 ]] || stop FAIL "The former gateway answered $code to the check account instead of 404" "Inspect the route of the model: oc get httproute -n private-models -o yaml"
    report PASS "The former gateway does not serve the model any more, not even to the account that it admitted before"
    completed
}

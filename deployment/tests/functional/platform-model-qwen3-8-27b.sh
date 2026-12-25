#!/usr/bin/env bash
# Functional test of platform-model-qwen3-8-27b. Run it with: ./deployment/deploy.sh test --component platform-model-qwen3-8-27b
# Prove that the gateway of the model rejects callers without permission and that the model on our GPU answers the check account, streams and calls a tool.
# It follows the gateway that the model names: the inference gateway of the Foundation, or Models-as-a-Service with an API key.
# Side effects: requests two tokens and at most one key, which expire after 10 minutes, and sends three short prompts with synthetic text. Needs a running GPU.
test_platform_model_qwen3_8_27b() {
    path=/private-models/qwen3-8-27b/v1/chat/completions
    request='{"model": "qwen3-8-27b", "max_tokens": 200, "messages": [{"role": "user", "content": "Answer with the single word ready."}]}'
    CALL_SECONDS=120
    account_token model-checks
    account_token default
    echo 'Authorization: Bearer invalid' >"$work/invalid"
    gateway=$(model_gateway) || stop FAIL "The model could not be read" "Resolve access, then rerun."
    case $gateway in
        openshift-ai-inference)
            allowed=$work/model-checks
            forward openshift-ingress service/openshift-ai-inference-openshift-ai-inference 443 || stop FAIL "The inference gateway could not be reached" "Run: ./deployment/deploy.sh validate --component platform-maas-operators"
            ask() { call_service openshift-ingress openshift-ai-inference-openshift-ai-inference "$@"; } ;;
        "$MAAS_GATEWAY")
            allowed=$work/key
            open_maas
            create_key key
            ask() { call_maas "$@"; } ;;
        *) stop FAIL "The model names no known gateway" "Compare the model with its component in Git." ;;
    esac
    report INFO "The model uses the gateway $gateway"
    # expect <code> <token file or ""> <finding>
    expect() {
        local code
        code=$(ask "$path" "$2" --request POST --header "Content-Type: application/json" --data "$request") || code=none
        [[ $code == "$1" ]] || stop FAIL "Expected status $1 and got $code: $3" "If a caller without permission got in, run ./deployment/deploy.sh gpu pause first. Then inspect the AuthPolicy in openshift-ingress."
        report PASS "$3"
    }
    expect 401 "" "The gateway rejects a caller without a token"
    expect 401 "$work/invalid" "The gateway rejects an invalid token"
    expect 403 "$work/default" "The gateway rejects an account without permission for this model"
    expect 200 "$allowed" "The model answers the check account"
    jq -e '.choices[0].message | ((.content // "") + (.reasoning_content // "") + (.reasoning // "")) | length > 0' "$work/answer" >/dev/null || stop FAIL "The answer has no text" "Inspect the log of the model."
    jq -e '.usage.prompt_tokens > 0 and .usage.completion_tokens > 0' "$work/answer" >/dev/null || stop FAIL "The answer reports no token usage" "Inspect the log of the model."
    report PASS "The answer contains text, $(jq -r '.usage.completion_tokens' "$work/answer") tokens"

    request=$(jq -c '. + {stream: true, stream_options: {include_usage: true}}' <<<"$request")
    expect 200 "$allowed" "The model accepts a streaming request"
    # Each line is "data: <JSON>", and the last one is "data: [DONE]".
    grep -q '^data: \[DONE\]' "$work/answer" && sed -n 's/^data: \({.*\)/\1/p' "$work/answer" | jq -se '
        (map(select(any(.choices[]?.delta; ((.content // "") + (.reasoning_content // "") + (.reasoning // "")) != ""))) | length) > 1 and ((map(.usage.completion_tokens // 0) | max) > 0)' >/dev/null ||
        stop FAIL "The stream has no text in parts or no token usage" "Inspect the log of the model."
    report PASS "The model streams its answer in parts and reports the token usage"

    request='{"model": "qwen3-8-27b", "max_tokens": 400, "tool_choice": "auto", "messages": [{"role": "user", "content": "Which time is it in Utrecht? Use the tool."}],
        "tools": [{"type": "function", "function": {"name": "get_time", "description": "Returns the time in a city", "parameters": {"type": "object", "properties": {"city": {"type": "string"}}, "required": ["city"]}}}]}'
    expect 200 "$allowed" "The model accepts a request with a tool"
    jq -e 'any(.choices[0].message.tool_calls[]?; .function.name == "get_time" and (.function.arguments | fromjson | .city != null))' "$work/answer" >/dev/null || stop FAIL "The model did not call the tool" "Check --tool-call-parser in model.yaml."
    report PASS "The model calls a tool with valid arguments"

    node=$(read_list Pod private-models | jq -r '[.items[] | select(.status.phase == "Running" and any(.spec.containers[]; .resources.limits["nvidia.com/gpu"] != null))
        | select(.metadata.labels["app.kubernetes.io/name"] == "qwen3-8-27b") | .spec.nodeName] | if length == 1 then .[0] else "" end') || node=""
    [[ -n $node ]] && read_resource Node "$node" | jq -e '.metadata.labels["cluster-api/accelerator"] == "nvidia-rtxpro6000"' >/dev/null || stop FAIL "The model does not run in one pod on the approved GPU worker" "Inspect: oc get pods -n private-models -o wide"
    report PASS "The model runs on the approved GPU worker"
    completed
}

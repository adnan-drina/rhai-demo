#!/usr/bin/env bash
# Functional test of platform-model-qwen3-8-27b. Run it with: ./deployment/deploy.sh test --component platform-model-qwen3-8-27b
# Prove that the model on our GPU gives the check account a visible answer, streams, reports its token usage and calls a tool.
# It follows the gateway that the model names. On the inference gateway of the Foundation it also proves who is refused.
# On Models-as-a-Service it uses an API key, and the tests of platform-maas and platform-model-publication prove the refusals.
# Side effects: requests at most two tokens that expire after 10 minutes and one key, which it revokes at every end. Sends three short prompts with synthetic text. Needs a running GPU.
test_platform_model_qwen3_8_27b() { model_answers qwen3-8-27b model-checks private-models; }
# model_answers <model> <service account> <its project> [<subscription>]: the test itself. The one of a candidate uses it too, so both prove the same.
model_answers() {
    model=$1 account=$2 path=/private-models/$1/v1/chat/completions key_id=""
    undo() { [[ -z $key_id ]] || revoke_key "$key_id" "$account"; }
    CALL_SECONDS=120
    # The model thinks before it answers, and both count towards max_tokens. So it gets more room than a short answer needs.
    request='{"model": "'"$model"'", "max_tokens": 1000, "messages": [{"role": "user", "content": "Count from one to ten in words."}]}'
    account_token "$account" "$3"
    gateway=$(model_gateway "$model") || stop FAIL "The model could not be read" "Resolve access, then rerun."
    # expect <code> <token file or ""> <finding>
    expect() {
        local code
        code=$(ask "$path" "$2" --request POST --header "Content-Type: application/json" --data "$request") || code=none
        [[ $code == "$1" ]] || stop FAIL "Expected status $1 and got $code: $3" "${4:-Inspect the log of the model. A 401, 403 or 429 comes from the gateway $gateway.}"
        report PASS "$3"
    }
    report INFO "The model uses the gateway $gateway"
    case $gateway in
        openshift-ai-inference)
            allowed=$work/$account
            forward openshift-ingress service/openshift-ai-inference-openshift-ai-inference 443 || stop FAIL "The inference gateway could not be reached" "Run: ./deployment/deploy.sh validate --component platform-maas-operators"
            ask() { call_service openshift-ingress openshift-ai-inference-openshift-ai-inference "$@"; }
            account_token default
            echo 'Authorization: Bearer invalid' >"$work/invalid"
            action="If a caller without permission got in, run ./deployment/deploy.sh gpu pause first. Then inspect the AuthPolicy in openshift-ingress."
            expect 401 "" "The gateway rejects a caller without a token" "$action"
            expect 401 "$work/invalid" "The gateway rejects an invalid token" "$action"
            expect 403 "$work/default" "The gateway rejects an account without permission for this model" "$action" ;;
        "$MAAS_GATEWAY")
            allowed=$work/key
            open_maas
            create_key key "${4:-$CHECKS}" "$account"
            ask() { call_maas "$@"; } ;;
        *) stop FAIL "The model names no known gateway" "Compare the model with its component in Git." ;;
    esac
    # shows <condition> <finding> <problem>: an answer that ran out of tokens says nothing about the model, so it counts as pending and not as a failure.
    shows() {
        if jq -e "$1" "$work/answer" >/dev/null; then report PASS "$2"
        elif jq -e '.choices[0].finish_reason == "length"' "$work/answer" >/dev/null; then stop PENDING "Cut off at max_tokens, so this is not shown: $2" "Rerun. If it happens again, raise max_tokens in this test."
        else stop FAIL "$3" "Inspect the log of the model."; fi
    }
    # Only .content is what a user sees. The thoughts of the model come in a field of their own and do not count.
    visible='.choices[0].finish_reason == "stop" and (.choices[0].message.content // "" | test("\\S")) and .usage.prompt_tokens > 0 and .usage.completion_tokens > 0'

    expect 200 "$allowed" "The model accepts a request of the account $account"
    shows "$visible" "The model gives a visible answer and reports its token usage" "The answer has no visible text or no token usage"

    request=$(jq -c '. + {stream: true, stream_options: {include_usage: true}}' <<<"$request")
    expect 200 "$allowed" "The model accepts a streaming request"
    # Each line is "data: <JSON>", and the last one is "data: [DONE]". Put the parts together to the form of a normal answer.
    grep -q '^data: \[DONE\]' "$work/answer" || stop FAIL "The stream has no end" "Inspect the log of the model."
    sed -n 's/^data: \({.*\)/\1/p' "$work/answer" | jq -s '[.[].choices[0]? | .delta.content // "" | select(. != "")] as $parts
        | {parts: ($parts | length), usage: (map(.usage // empty) | last), choices: [{message: {content: ($parts | add)}, finish_reason: (map(.choices[0]?.finish_reason // empty) | last)}]}' >"$work/stream" ||
        stop FAIL "The stream could not be read" "Inspect the log of the model."
    mv "$work/stream" "$work/answer"
    shows ".parts > 1 and $visible" "The model streams its visible answer in parts and reports its token usage" "The stream has no visible text in parts or no token usage"

    request='{"model": "'"$model"'", "max_tokens": 1000, "tool_choice": "auto", "messages": [{"role": "user", "content": "Which time is it in Utrecht? Use the tool."}],
        "tools": [{"type": "function", "function": {"name": "get_time", "description": "Returns the time in a city", "parameters": {"type": "object", "properties": {"city": {"type": "string"}}, "required": ["city"]}}}]}'
    expect 200 "$allowed" "The model accepts a request with a tool"
    shows 'any(.choices[0].message.tool_calls[]?; .function.name == "get_time" and (.function.arguments | fromjson? | .city != null))' "The model calls a tool with valid arguments" "The model did not call the tool. Check --tool-call-parser in model.yaml"
    completed
}

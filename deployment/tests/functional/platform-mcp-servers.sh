#!/usr/bin/env bash
# Functional test of platform-mcp-servers. Run it with: ./deployment/deploy.sh test --component platform-mcp-servers
# Prove which tools each server offers, that permitted reads are answered and that a caller without a token is refused.
# A tool reports every problem as an error without a code, so an error proves no refusal. The README says how a person verifies those.
# Side effects: requests two tokens that expire after 10 minutes, for an account that may only read what OpenShift-MCP reads and for one without permissions.
#   Your own token never goes to a server. Changes nothing.
#   Reaches the servers through a forwarded port, so it does not test their network policies.
test_platform_mcp_servers() {
    # post <file with the message> [<curl option>...]: print the status code.
    post() {
        local message=$1
        shift
        curl --silent --max-time 30 --write-out '%{http_code}' "$@" --header "Content-Type: application/json" \
            --header "Accept: application/json, text/event-stream" --data "@$message" "http://127.0.0.1:$local_port/mcp" || echo none
    }
    # ask <header file or ""> <method> <parameters as JSON>: start a session, ask in it, print the status code and leave the message in $work/answer.
    ask() {
        local args=() code
        [[ -z $1 ]] || args=(--header "@$1")
        # The servers answer nothing outside a session. If one refuses the session, its status code is the result.
        code=$(post "$work/initialize" ${args[@]+"${args[@]}"} --dump-header "$work/headers" --output /dev/null)
        [[ $code == 200 ]] || { echo "$code"; return; }
        tr -d '\r' <"$work/headers" | grep -i '^mcp-session-id:' >"$work/session" || true
        jq -nc --arg method "$2" --argjson params "$3" '{jsonrpc: "2.0", id: 1, method: $method, params: $params}' >"$work/request"
        post "$work/request" ${args[@]+"${args[@]}"} --header "@$work/session" --output "$work/raw"
        # The server answers as events. A notice can come before the answer, which carries the ID of the request.
        if grep -q '^data: ' "$work/raw"; then sed -n 's/^data: //p' "$work/raw" | jq -c 'select(.id == 1)'; else cat "$work/raw"; fi >"$work/answer"
    }
    # call <header file or ""> <tool> <arguments as JSON>: answered, with content | error, from the server or the tool | inconclusive | the status code, if it is not 200
    call() {
        local code
        code=$(ask "$1" tools/call "$(jq -nc --arg name "$2" --argjson arguments "$3" '{name: $name, arguments: $arguments}')")
        [[ $code == 200 ]] || { echo "$code"; return; }
        jq -r 'if .error != null or .result.isError == true then "error" elif (.result.content | type) == "array" and (.result.content | length) > 0 then "answered" else "inconclusive" end' "$work/answer"
    }
    # finds_model <server> [<header file>]: a permitted read has to return the published model.
    finds_model() {
        [[ $(call "${2:-}" resources_list "$models") == answered ]] && grep -q qwen3-8-27b "$work/answer" || stop FAIL "$1 does not return the published model to a permitted account" "Compare inspector.yaml."
    }
    # no_answer <what was asked> <header file or ""> <tool> <arguments as JSON>: an answer is a failure. Anything else proves nothing.
    no_answer() {
        local asked=$1
        shift
        [[ $(call "$@") != answered ]] || stop FAIL "$asked got an answer" "Set runtime.replicas of the server to 0 in Git. Then compare its configuration and permissions."
        report INFO "$asked got no answer. The reason is inconclusive, so verify it by hand"
    }
    tools() { [[ $(ask "$1" tools/list '{}') == 200 ]] && jq -r '[.result.tools[].name] | sort | join(" ")' "$work/answer"; }
    open() { forward mcp-servers "service/$1" 8080 || stop FAIL "The server $1 could not be reached" "Run: ./deployment/deploy.sh validate --component platform-mcp-servers"; }
    echo '{"jsonrpc": "2.0", "id": 0, "method": "initialize", "params": {"protocolVersion": "2025-03-26", "capabilities": {}, "clientInfo": {"name": "functional-test", "version": "1"}}}' >"$work/initialize"
    models='{"apiVersion": "maas.opendatahub.io/v1alpha1", "kind": "MaaSModelRef", "namespace": "private-models"}'
    secrets='{"apiVersion": "v1", "kind": "Secret", "namespace": "private-models"}'

    open openshift-mcp
    found=$(tools "") || stop FAIL "OpenShift-MCP does not list its tools" "Inspect: oc logs deployment/openshift-mcp -n mcp-servers"
    [[ $found == "events_list pods_get pods_list_in_namespace resources_get resources_list" ]] || stop FAIL "OpenShift-MCP offers other tools than Git selects: $found" "Compare openshift-mcp-config.yaml."
    report PASS "OpenShift-MCP offers its five tools for reading and no other"
    finds_model OpenShift-MCP
    report PASS "It returns the published model"
    no_answer "OpenShift-MCP, asked for Secrets," "" resources_list "$secrets"
    no_answer "OpenShift-MCP, asked for another project," "" pods_list_in_namespace '{"namespace": "demo-sandbox"}'

    open openshift-mcp-readwrite
    [[ $(call "" resources_list "$models") == 401 ]] || stop FAIL "OpenShift-MCP-ReadWrite did not refuse a caller without a token with 401" "Compare openshift-mcp-readwrite-config.yaml."
    report PASS "OpenShift-MCP-ReadWrite refuses a caller without a token"
    # The account of OpenShift-MCP may read the models and change nothing. Its token is enough to show a permitted read.
    account_token openshift-mcp mcp-servers
    found=$(tools "$work/openshift-mcp") || stop FAIL "OpenShift-MCP-ReadWrite does not list its tools" "Inspect: oc logs deployment/openshift-mcp-readwrite -n mcp-servers"
    jq -e '(.result.tools | length) > 0 and all(.result.tools[]; .annotations.readOnlyHint == true)' "$work/answer" >/dev/null || stop FAIL "OpenShift-MCP-ReadWrite offers no tool, or one that changes something: $found" "Compare openshift-mcp-readwrite-config.yaml."
    finds_model OpenShift-MCP-ReadWrite "$work/openshift-mcp"
    report PASS "It returns the published model to a permitted account and offers no tool that changes something"
    no_answer "OpenShift-MCP-ReadWrite, asked for Secrets," "$work/openshift-mcp" resources_list "$secrets"
    echo 'Authorization: Bearer invalid' >"$work/invalid"
    no_answer "An invalid token" "$work/invalid" resources_list "$models"
    account_token default
    no_answer "An account without permission" "$work/default" resources_list "$models"
    completed
}

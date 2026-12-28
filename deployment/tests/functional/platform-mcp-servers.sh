#!/usr/bin/env bash
# Functional test of platform-mcp-servers. Run it with: ./deployment/deploy.sh test --component platform-mcp-servers
# Prove which tools each server offers, that permitted reads are answered and that a caller without a token is refused.
# A tool reports every problem as an error without a code, so an error proves no refusal. The README says how a person verifies those.
# Side effects: requests three tokens that expire after 10 minutes, for an account that may only read what OpenShift-MCP reads and for two without permissions.
#   Your own token never goes to a server. Changes nothing.
#   Reaches the servers and the gateway through a forwarded port, so it does not test the network policies in front of them.
test_platform_mcp_servers() {
    # post <file with the message> [<curl option>...]: print the status code. It goes to $server, with the options in ${extra[@]}.
    extra=()
    post() {
        local message=$1
        shift
        curl --silent --max-time 30 --write-out '%{http_code}' ${extra[@]+"${extra[@]}"} "$@" --header "Content-Type: application/json" \
            --header "Accept: application/json, text/event-stream" --data "@$message" "$server" || echo none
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
    # finds_model <server> [<header file>] [<prefix of the tools>]: a permitted read has to return the published model.
    finds_model() {
        [[ $(call "${2:-}" "${3:-}resources_list" "$models") == answered ]] && grep -q qwen3-8-27b "$work/answer" || stop FAIL "$1 does not return the published model to a permitted account" "Compare inspector.yaml."
    }
    # no_answer <what was asked> <header file or ""> <tool> <arguments as JSON>: an answer is a failure. Anything else proves nothing.
    no_answer() {
        local asked=$1
        shift
        [[ $(call "$@") != answered ]] || stop FAIL "$asked got an answer" "Set runtime.replicas of the server to 0 in Git. Then compare its configuration and permissions."
        report INFO "$asked got no answer. The reason is inconclusive, so verify it by hand"
    }
    tools() { [[ $(ask "$1" tools/list '{}') == 200 ]] && jq -r '[.result.tools[].name] | sort | join(" ")' "$work/answer"; }
    open() {
        forward mcp-servers "service/$1" 8080 || stop FAIL "The server $1 could not be reached" "Run: ./deployment/deploy.sh validate --component platform-mcp-servers"
        server="http://127.0.0.1:$local_port/mcp"
    }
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

    # As OpenShift Lightspeed calls: through the gateway, with the token of a user and the name of the virtual server.
    forward openshift-ingress "service/$MCP_GATEWAY" 443 || stop FAIL "The MCP Gateway could not be reached" "Run: ./deployment/deploy.sh validate --component platform-mcp-servers"
    code=$(call_service openshift-ingress "$MCP_GATEWAY" /mcp "" --request POST) || code=none
    [[ $code == 401 ]] || stop FAIL "The MCP Gateway answered a caller without a token with $code instead of 401" "Inspect: oc describe authpolicy mcp-gateway -n openshift-ingress"
    server="https://$MCP_GATEWAY.openshift-ingress.svc:$local_port/mcp"
    extra=(--cacert "$work/service-ca.crt" --resolve "$MCP_GATEWAY.openshift-ingress.svc:$local_port:127.0.0.1" --header "X-Mcp-Virtualserver: mcp-servers/lightspeed")
    code=$(call "$work/default" openshift_resources_list "$models")
    [[ $code == 403 ]] || stop FAIL "The MCP Gateway answered an account outside the audience with $code instead of 403" "Compare gateway-access.yaml."
    report PASS "The MCP Gateway refuses a caller without a token and an account outside the audience"
    found=$(tools "$work/openshift-mcp") || stop FAIL "The virtual server lightspeed does not list its tools" "Inspect: oc describe mcpvirtualserver lightspeed -n mcp-servers"
    wanted=$(desired platform-mcp-servers | jq -r 'select(.kind == "MCPVirtualServer") | .spec.tools | sort | join(" ")')
    [[ $found == "$wanted" ]] || stop FAIL "The virtual server lightspeed offers other tools than Git selects: $found" "Compare gateway-extension.yaml and openshift-mcp-readonly-config.yaml."
    finds_model "The MCP Gateway" "$work/openshift-mcp" openshift_
    report PASS "It offers the tools of the virtual server, and one returns the published model to a permitted account"
    no_answer "The MCP Gateway, asked for a project that the caller may not read," "$work/openshift-mcp" openshift_pods_list_in_namespace '{"namespace": "demo-sandbox"}'
    no_answer "The MCP Gateway, asked for Secrets," "$work/openshift-mcp" openshift_resources_list "$secrets"
    # The virtual server only selects what is listed. The server itself must not have the tool.
    no_answer "The MCP Gateway, asked for a tool outside the virtual server," "$work/openshift-mcp" openshift_namespaces_list '{}'
    account_token openshift-mcp-readonly mcp-servers
    no_answer "An account that may pass the MCP Gateway and read nothing" "$work/openshift-mcp-readonly" openshift_resources_list "$models"
    completed
}

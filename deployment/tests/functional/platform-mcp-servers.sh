#!/usr/bin/env bash
# Functional test of platform-mcp-servers. Run it with: ./deployment/deploy.sh test --component platform-mcp-servers
# Prove which tools each server offers, that permitted reads are answered and that everybody else gets nothing.
# A tool reports a refusal as an error without a code. OpenShift itself confirms what each account may not read, so an error of the tool then shows that nothing got out.
# Side effects: requests three tokens that expire after 10 minutes, for an account that may only read what OpenShift-MCP reads and for two without permissions.
#   Your own token never goes to a server. Asks for a change that OpenShift has to refuse, so it changes nothing. A permitted change belongs to the acceptance of the assistant.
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
    # closed <what was asked> <header file or ""> <tool> <arguments as JSON>: only for something that check_access has shown to be forbidden to this account.
    closed() {
        local asked=$1 result
        shift
        result=$(call "$@")
        case $result in
            error) report PASS "$asked returns an error and no data" ;;
            answered) stop FAIL "$asked got an answer" "Set runtime.replicas of the server to 0 in Git. Then compare its configuration and permissions." ;;
            *) report PENDING "$asked got neither data nor an error of the tool ($result), which proves nothing" "Inspect the log of the server, then rerun." ;;
        esac
    }
    tools() { [[ $(ask "$1" tools/list '{}') == 200 ]] && jq -r '[.result.tools[].name] | sort | join(" ")' "$work/answer"; }
    open() {
        forward mcp-servers "service/$1" 8080 || stop FAIL "The server $1 could not be reached" "Run: ./deployment/deploy.sh validate --component platform-mcp-servers"
        server="http://127.0.0.1:$local_port/mcp"
    }
    echo '{"jsonrpc": "2.0", "id": 0, "method": "initialize", "params": {"protocolVersion": "2025-03-26", "capabilities": {}, "clientInfo": {"name": "functional-test", "version": "1"}}}' >"$work/initialize"
    models='{"apiVersion": "maas.opendatahub.io/v1alpha1", "kind": "MaaSModelRef", "namespace": "private-models"}'
    secrets='{"apiVersion": "v1", "kind": "Secret", "namespace": "private-models"}'

    inspector="system:serviceaccount:mcp-servers:openshift-mcp|system:serviceaccounts system:serviceaccounts:mcp-servers"
    check_access <<END
$inspector|list|/secrets||private-models|no|may not list Secrets in private-models
$inspector|list|/pods||demo-sandbox|no|may not list pods in demo-sandbox
$inspector|create|/configmaps||demo-sandbox|no|may not create a ConfigMap in demo-sandbox
system:serviceaccount:mcp-servers:openshift-mcp-readonly|system:serviceaccounts system:serviceaccounts:mcp-servers|list|maas.opendatahub.io/maasmodelrefs||private-models|no|may not list the published models
system:serviceaccount:private-models:default|system:serviceaccounts system:serviceaccounts:private-models|list|maas.opendatahub.io/maasmodelrefs||private-models|no|may not list the published models
END

    open openshift-mcp
    found=$(tools "") || stop FAIL "OpenShift-MCP does not list its tools" "Inspect: oc logs deployment/openshift-mcp -n mcp-servers"
    [[ $found == "events_list pods_get pods_list_in_namespace resources_get resources_list" ]] || stop FAIL "OpenShift-MCP offers other tools than Git selects: $found" "Compare openshift-mcp-config.yaml."
    report PASS "OpenShift-MCP offers its five tools for reading and no other"
    finds_model OpenShift-MCP
    report PASS "It returns the published model"
    closed "A request for Secrets" "" resources_list "$secrets"
    closed "A request for another project" "" pods_list_in_namespace '{"namespace": "demo-sandbox"}'

    # The account of OpenShift-MCP may read the models and change nothing.
    account_token openshift-mcp mcp-servers
    account_token default
    change=$(jq -nc '{resource: ({apiVersion: "v1", kind: "ConfigMap", metadata: {name: "functional-test", namespace: "demo-sandbox"}} | tojson)}')
    open openshift-mcp-readwrite
    found=$(tools "") || stop FAIL "OpenShift-MCP-ReadWrite does not list its tools" "Inspect: oc logs deployment/openshift-mcp-readwrite -n mcp-servers"
    [[ $found == resources_create_or_update ]] || stop FAIL "OpenShift-MCP-ReadWrite offers other tools than the one that the owner approved: $found" "Compare openshift-mcp-readwrite-config.yaml."
    report PASS "OpenShift-MCP-ReadWrite offers one tool, which creates or updates a resource"
    # The account of the server has no permission, so a call without a token must not change anything either.
    closed "A change without a token" "" resources_create_or_update "$change"
    closed "A change by an account without permission" "$work/openshift-mcp" resources_create_or_update "$change"

    # As OpenShift Lightspeed calls: through the gateway, with the token of a user and the name of the virtual server.
    forward openshift-ingress "service/$MCP_GATEWAY" 443 || stop FAIL "The MCP Gateway could not be reached" "Run: ./deployment/deploy.sh validate --component platform-mcp-servers"
    code=$(call_service openshift-ingress "$MCP_ADDRESS" /mcp "" --request POST) || code=none
    [[ $code == 401 ]] || stop FAIL "The MCP Gateway answered a caller without a token with $code instead of 401" "Inspect: oc describe authpolicy mcp-gateway -n openshift-ingress"
    server="https://$MCP_ADDRESS.openshift-ingress.svc:$local_port/mcp"
    extra=(--cacert "$work/service-ca.crt" --resolve "$MCP_ADDRESS.openshift-ingress.svc:$local_port:127.0.0.1")
    code=$(call "$work/default" openshift_resources_list "$models")
    [[ $code == 403 ]] || stop FAIL "The MCP Gateway answered an account outside the audience with $code instead of 403" "Compare gateway-access.yaml."
    report PASS "The MCP Gateway refuses a caller without a token and an account outside the audience"
    # A virtual server only selects what is listed. Without one the gateway lists all that can be called, and two tools of its own for finding others.
    found=$(tools "$work/openshift-mcp") || stop FAIL "The MCP Gateway does not list its tools" "Inspect: oc describe mcpserverregistration -n mcp-servers"
    writing=$(jq -r '[.result.tools[] | select(.name | IN("discover_tools", "select_tools") | not) | select(.annotations.readOnlyHint != true) | .name] | sort | join(" ")' "$work/answer")
    # tools_of <virtual server>: what Git selects for it
    tools_of() { desired platform-mcp-servers | jq -r --arg name "$1" 'select(.kind == "MCPVirtualServer" and .metadata.name == $name) | .spec.tools | sort | join(" ")'; }
    [[ $writing == change_resources_create_or_update && $writing == "$(tools_of lightspeed-remediation)" ]] || stop FAIL "The tools behind the gateway that change something are not the one that the owner approved: ${writing:-none}" "Compare the configurations of both servers and gateway-extension.yaml."
    report PASS "Only the approved tool behind the gateway changes something, and it is not marked as reading"
    code=$(call "$work/openshift-mcp" change_resources_create_or_update "$change")
    [[ $code == 403 ]] || stop FAIL "The MCP Gateway answered a change by an account outside rhods-admins with $code instead of 403" "Compare gateway-access.yaml."
    report PASS "The MCP Gateway refuses a change by an account that may only read"
    extra+=(--header "X-Mcp-Virtualserver: mcp-servers/lightspeed")
    found=$(tools "$work/openshift-mcp") || stop FAIL "The virtual server lightspeed does not list its tools" "Inspect: oc describe mcpvirtualserver lightspeed -n mcp-servers"
    wanted=$(tools_of lightspeed)
    [[ $found == "$wanted" ]] || stop FAIL "The virtual server lightspeed offers other tools than Git selects: $found" "Compare gateway-extension.yaml and openshift-mcp-readonly-config.yaml."
    finds_model "The MCP Gateway" "$work/openshift-mcp" openshift_
    report PASS "It offers the tools of the virtual server, and one returns the published model to a permitted account"
    closed "A request for Secrets" "$work/openshift-mcp" openshift_resources_list "$secrets"
    account_token openshift-mcp-readonly mcp-servers
    closed "The same request by an account that may pass the gateway and read nothing" "$work/openshift-mcp-readonly" openshift_resources_list "$models"
    completed
}

#!/usr/bin/env bash
# Functional test of platform-mcp-servers. Run it with: ./deployment/deploy.sh test --component platform-mcp-servers
# Prove what each server offers and refuses: its tools, reads within the permissions, Secrets, other projects, and callers without a valid token.
# Side effects: requests one token that expires after 10 minutes, for an account without permissions. The only write is one that the cluster must refuse.
#   Reaches the servers through a forwarded port, so it does not test their network policies.
test_platform_mcp_servers() {
    # ask <header file or ""> <method> <parameters as JSON>: print the status code and leave the message in $work/answer.
    ask() {
        local args=()
        [[ -z $1 ]] || args=(--header "@$1")
        jq -nc --arg method "$2" --argjson params "$3" '{jsonrpc: "2.0", id: 1, method: $method, params: $params}' >"$work/request"
        curl --silent --max-time 30 --output "$work/raw" --write-out '%{http_code}' ${args[@]+"${args[@]}"} --header "Content-Type: application/json" \
            --header "Accept: application/json, text/event-stream" --data "@$work/request" "http://127.0.0.1:$local_port/mcp" || echo none
        # The server answers as one event.
        if grep -q '^data: ' "$work/raw"; then sed -n 's/^data: //p' "$work/raw"; else cat "$work/raw"; fi >"$work/answer"
    }
    # call <header file or ""> <tool> <arguments as JSON>: allowed, refused, or the status code of a request that did not get that far.
    call() {
        local code
        code=$(ask "$1" tools/call "$(jq -nc --arg name "$2" --argjson arguments "$3" '{name: $name, arguments: $arguments}')")
        [[ $code == 200 ]] || { echo "$code"; return; }
        jq -r 'if .error != null or .result.isError == true then "refused" else "allowed" end' "$work/answer"
    }
    tools() { [[ $(ask "$1" tools/list '{}') == 200 ]] && jq -r '[.result.tools[].name] | sort | join(" ")' "$work/answer"; }
    open() { forward mcp-servers "service/$1" 8080 || stop FAIL "The server $1 could not be reached" "Run: ./deployment/deploy.sh validate --component platform-mcp-servers"; }
    models='{"apiVersion": "maas.opendatahub.io/v1alpha1", "kind": "MaaSModelRef", "namespace": "private-models"}'
    secrets='{"apiVersion": "v1", "kind": "Secret", "namespace": "private-models"}'

    open openshift-mcp
    found=$(tools "") || stop FAIL "OpenShift-MCP does not list its tools" "Inspect: oc logs deployment/openshift-mcp -n mcp-servers"
    [[ $found == "events_list pods_get pods_list_in_namespace resources_get resources_list" ]] || stop FAIL "OpenShift-MCP offers other tools than Git selects: $found" "Compare openshift-mcp-config.yaml."
    report PASS "OpenShift-MCP offers its five tools for reading and no other"
    [[ $(call "" resources_list "$models") == allowed ]] && grep -q qwen3-8-27b "$work/answer" || stop FAIL "OpenShift-MCP does not find the published model" "Compare inspector.yaml."
    [[ $(call "" resources_list "$secrets") == refused ]] || stop FAIL "OpenShift-MCP did not refuse to read Secrets" "Stop it: remove its Application source from Git, then compare the configuration."
    [[ $(call "" pods_list_in_namespace '{"namespace": "demo-sandbox"}') == refused ]] || stop FAIL "OpenShift-MCP reads a project outside its scope" "Compare the bindings of rhai-demo-model-inspector."
    report PASS "It finds the published model, and it is refused Secrets and other projects"

    open openshift-mcp-readwrite
    code=$(call "" resources_list "$models")
    [[ $code == 401 ]] || stop FAIL "OpenShift-MCP-ReadWrite answered a caller without a token with $code instead of 401" "Compare openshift-mcp-readwrite-config.yaml."
    echo 'Authorization: Bearer invalid' >"$work/invalid"
    [[ $(call "$work/invalid" resources_list "$models") =~ ^(refused|401)$ ]] || stop FAIL "OpenShift-MCP-ReadWrite accepted an invalid token" "Compare openshift-mcp-readwrite-config.yaml."
    report PASS "OpenShift-MCP-ReadWrite refuses a caller without a token and one with an invalid token"
    { printf 'Authorization: Bearer '; oc whoami --show-token; } >"$work/admin"
    found=$(tools "$work/admin") || stop FAIL "OpenShift-MCP-ReadWrite does not list its tools" "Inspect: oc logs deployment/openshift-mcp-readwrite -n mcp-servers"
    ! grep -qE 'delete|exec|scale|create_or_update' <<<"$found" || stop FAIL "OpenShift-MCP-ReadWrite offers a destructive tool: $found" "Compare openshift-mcp-readwrite-config.yaml."
    [[ $(call "$work/admin" resources_list "$models") == allowed ]] || stop FAIL "OpenShift-MCP-ReadWrite does not answer an administrator" "Inspect: oc logs deployment/openshift-mcp-readwrite -n mcp-servers"
    [[ $(call "$work/admin" resources_list "$secrets") == refused ]] || stop FAIL "OpenShift-MCP-ReadWrite read Secrets for an administrator" "Compare openshift-mcp-readwrite-config.yaml."
    report PASS "It answers an administrator, but reads no Secret and offers no destructive tool"
    account_token default
    [[ $(call "$work/default" resources_list "$models") == refused ]] || stop FAIL "OpenShift-MCP-ReadWrite reads models for an account without permission" "Compare the permissions of its service account, which should have none."
    [[ $(call "$work/default" pods_run '{"namespace": "private-models", "image": "registry.invalid/none", "name": "must-be-refused"}') == refused ]] ||
        stop FAIL "OpenShift-MCP-ReadWrite created a pod for an account without permission" "Delete the pod must-be-refused in private-models, then compare the configuration."
    report PASS "An account without permission can neither read nor create anything through it"
    completed
}

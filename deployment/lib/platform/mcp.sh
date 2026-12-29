#!/usr/bin/env bash
# The shared MCP servers, their entries in the MCP registry of MLflow, and the certificate that the MCP Gateway trusts.
# Source it. A step carries the ID of its component, and commands/step.sh runs it. The README of the component says why it is needed.

MCP_NS=mcp-servers MCP_VERSION=1.1.0 MCP_GATEWAY=mcp-gateway-openshift-default MCP_ADDRESS=mcp
# mcp_entries: "<server> <project>" for each project in which Git wants a server registered. The servers behind the gateway are in none.
mcp_entries() { desired platform-mcp-servers | jq -r 'select(.kind == "MCPServer") | .metadata as $m | $m.annotations["rhai-demo/registered-in"] // "" | split(" ")[] | "\($m.name) \(.)"'; }
mcp_url() { echo "http://$1.$MCP_NS.svc.cluster.local:8080/mcp"; }
# open_registry: reach MLflow with your own login. Each request names the project whose registry it means.
open_registry() {
    { printf 'Authorization: Bearer '; oc whoami --show-token; } >"$work/registry" 2>"$work/error" && forward redhat-ods-applications service/mlflow 8443 ||
        stop FAIL "The registry of MCP servers could not be reached" "Run: ./deployment/deploy.sh validate --component platform-mlflow"
}
# registry <project> <method> <path> [<JSON>]: write the answer to $work/answer and print the status code.
registry() {
    local args=(--request "$2" --header "X-MLFLOW-WORKSPACE: $1" --header "Content-Type: application/json")
    [[ -z ${4:-} ]] || args+=(--data "$4")
    call_service redhat-ods-applications mlflow "/mlflow/api/3.0/mlflow/mcp-servers/$3" "$work/registry" "${args[@]}" || echo none
}
# mcp_entry_state <server> <project>: absent, current or different.
mcp_entry_state() {
    local code
    code=$(registry "$2" GET "io.github.openshift/$1")
    case "$code" in
        404) echo absent ;;
        200) jq -r --arg url "$(mcp_url "$1")" 'if .status == "active" and .access_endpoints[0].url == $url then "current" else "different" end' "$work/answer" ;;
        *) return 1 ;;
    esac
}

# trust_gateway: give the MCP Gateway the issuer of its own certificate, as Red Hat’s guide for private issuers describes. OpenShift offers it as a ConfigMap,
# and the gateway wants a Secret. Side effects: creates that Secret, or updates it after OpenShift renewed the issuer. The certificate is public.
trust_gateway() {
    read_resource ConfigMap openshift-service-ca.crt "$MCP_NS" | jq -e '{apiVersion: "v1", kind: "Secret", type: "Opaque", data: {"ca.crt": (.data["service-ca.crt"] | strings | @base64)},
        metadata: {name: "mcp-gateway-ca", namespace: .metadata.namespace, labels: {"mcp.kuadrant.io/secret": "true", "app.kubernetes.io/managed-by": "rhai-demo"}}}' >"$work/issuer" ||
        stop PENDING "OpenShift has not published the issuer of its certificates in $MCP_NS yet" "Rerun in a minute."
    apply "$work/issuer" "certificate"
    report PASS "The MCP Gateway trusts the certificates of OpenShift services"
}

# Register the servers, so that Gen AI Studio offers each one in its projects. MLflow keeps the registry in its database, and no resource describes an entry.
# Side effects: creates an entry that does not exist yet. An existing one stays unchanged, even if it differs.
configure_platform_mcp_servers() {
    if [[ ${1:-} == --plan ]]; then
        report INFO "Would let the MCP Gateway trust the certificates of OpenShift services"
        while read -r server project; do report INFO "Would register $server in the project $project if it is not registered there"; done < <(mcp_entries)
        finish
    fi
    trust_gateway
    open_registry
    while read -r server project; do
        state=$(mcp_entry_state "$server" "$project") || stop FAIL "The registry of $project could not be read" "Inspect: oc logs deployment/mlflow -c mlflow -n redhat-ods-applications"
        # Validation then reports it as pending, so a person reviews it.
        if [[ $state != absent ]]; then report INFO "$server is registered in $project and stays unchanged"; continue; fi
        details=$(desired platform-mcp-servers | jq -c --arg server "$server" --arg version "$MCP_VERSION" 'select(.kind == "MCPServer" and .metadata.name == $server) | .metadata.annotations
            | {name: "io.github.openshift/\($server)", title: ."openshift.io/display-name", description: ."openshift.io/description", version: $version}')
        guard
        code=$(registry "$project" POST "io.github.openshift/$server/versions" "$(jq -c '{server_json: ., status: "active", source: "https://github.com/openshift/openshift-mcp-server"}' <<<"$details")")
        [[ $code == 200 ]] && code=$(registry "$project" PATCH "io.github.openshift/$server" "$(jq -c '{display_name: .title, description}' <<<"$details")")
        [[ $code == 200 ]] && code=$(registry "$project" POST "io.github.openshift/$server/endpoints" "$(jq -nc --arg url "$(mcp_url "$server")" --arg version "$MCP_VERSION" '{url: $url, server_version: $version}')")
        [[ $code == 200 ]] || stop FAIL "$server could not be registered in $project (status $code)" "Inspect: oc logs deployment/mlflow -c mlflow -n redhat-ods-applications"
        report PASS "Registered $server in $project"
    done < <(mcp_entries)
    finish
}

# Whether the gateway admits only checked callers and knows its servers, and whether the registry still leads to our servers. Whoever may edit a project
# can change its entries.
validate_platform_mcp_servers() {
    check_ready "The policy of the MCP Gateway" AuthPolicy.v1.kuadrant.io mcp-gateway openshift-ingress Enforced
    check_ready "OpenShift-MCP-ReadOnly at the MCP Gateway" MCPServer.v1beta1.mcp.x-k8s.io openshift-mcp-readonly "$MCP_NS" GatewayRegistered
    check_ready "OpenShift-MCP-ReadWrite at the MCP Gateway" MCPServer.v1beta1.mcp.x-k8s.io openshift-mcp-readwrite "$MCP_NS" GatewayRegistered
    type=$(read_resource Service "$MCP_GATEWAY" openshift-ingress | jq -r '.spec.type // "absent"') || type=unreadable
    if [[ $type == ClusterIP ]]; then report PASS "The MCP Gateway is reachable only inside the cluster"
    elif [[ $type =~ ^(absent|unreadable)$ ]]; then report PENDING "The service of the MCP Gateway is $type" "Inspect: oc describe gateway mcp-gateway -n openshift-ingress"
    else report FAIL "The MCP Gateway is exposed through a $type service" "Restore gateway.yaml before an assistant uses it."; fi
    open_registry
    while read -r server project; do
        state=$(mcp_entry_state "$server" "$project") || state=unreadable
        if [[ $state == current ]]; then report PASS "$server is registered in $project"; else
            report PENDING "The entry of $server in $project is $state" "Compare it under AI hub, MCP servers. Do not enter a token there before it leads to $(mcp_url "$server")."; fi
    done < <(mcp_entries)
    finish
}

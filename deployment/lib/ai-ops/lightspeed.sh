#!/usr/bin/env bash
# The key with which OpenShift Lightspeed calls the approved model, the name of its list of tools, and what its status does not show.
# Source it. A step carries the ID of its component, and commands/step.sh runs it. The README of the component says why it is needed.
AI_OPS_NS=openshift-lightspeed AI_OPS_ACCOUNT=lightspeed-model-access AI_OPS_SECRET=maas-api-key AI_OPS_SUBSCRIPTION=lightspeed
# <namespace>/<name> of the MCPVirtualServer that the Platform provides for Lightspeed. This is a name and no credential.
AI_OPS_TOOLS=mcp-servers/lightspeed

# ai_ops_key: "<absent|foreign|expired|expiring|current> <key ID> <last day>" of the key that Lightspeed uses. Prints nothing of the key itself.
# It is expiring for its last 14 days, so a session that is planned ahead does not lose it.
ai_ops_key() {
    read_resource Secret "$AI_OPS_SECRET" "$AI_OPS_NS" | jq -er --arg label "$MARKER" 'if . == null then "absent"
        elif .metadata.labels["app.kubernetes.io/managed-by"] != $label or (.data.apitoken // "") == "" then "foreign"
        else .metadata.annotations as $a | ($a["rhai-demo/api-key-expires"] // "1970-01-01") as $day | (("\($day)T00:00:00Z" | fromdateiso8601) - now) as $left
            | "\(if $left < 0 then "expired" elif $left < 14 * 86400 then "expiring" else "current" end) \($a["rhai-demo/api-key-id"] // "unknown") \($day)" end'
}

# configure_ai_ops_tools [--plan]: create the Secret that names the list of tools, if it is absent. Nothing before the stage with the cluster tools.
# Lightspeed takes the value of this header only from a Secret, and Argo CD has no right to create one.
configure_ai_ops_tools() {
    local name found
    name=$(desired ai-ops-lightspeed | jq -r 'select(.kind == "OLSConfig") | .spec.mcpServers[]?.headers[]?.valueFrom | select(.type == "secret").secretRef.name') &&
        { [[ -z $name ]] || found=$(read_resource Secret "$name" "$AI_OPS_NS"); } || stop FAIL "The Secret with the list of tools could not be read" "Resolve access, then rerun. Nothing was changed."
    [[ -n $name && $found == null ]] || return 0
    if [[ ${1:-} == --plan ]]; then report INFO "Would write the name $AI_OPS_TOOLS into the Secret $name"; return; fi
    (guard) && oc --request-timeout=15s create secret generic "$name" -n "$AI_OPS_NS" --from-literal=header="$AI_OPS_TOOLS" >/dev/null 2>"$work/error" ||
        stop FAIL "The Secret $name could not be written, so Lightspeed gets no tools" "Check permissions, then rerun."
    report PASS "Lightspeed will ask the MCP Gateway for the tools of $AI_OPS_TOOLS"
}

# Give Lightspeed its own key of Models-as-a-Service. MaaS creates keys only through its API, and Git holds no credentials.
# Side effects: one API key of the subscription lightspeed for 90 days, the longest that MaaS accepts, and the Secret that holds it. A rerun keeps
# a key that is valid for more than 14 days. Otherwise it replaces and revokes it, and the Operator restarts Lightspeed.
# From the stage with the cluster tools on, it also writes the Secret that names their list.
configure_ai_ops_lightspeed() {
    local found state old day code id
    configure_ai_ops_tools "$@"
    found=$(ai_ops_key) || stop FAIL "The key of Lightspeed could not be read" "Resolve access, then rerun. Nothing was changed."
    read -r state old day <<<"$found"
    [[ $state != foreign ]] || stop FAIL "The Secret $AI_OPS_SECRET in $AI_OPS_NS was not created by this command" "Its owner has to remove it first. Nothing was changed."
    if [[ $state == current ]]; then report PASS "Lightspeed has a key until $day"; finish; fi
    if [[ ${1:-} == --plan ]]; then report INFO "Would create a key of the subscription $AI_OPS_SUBSCRIPTION for 90 days and the Secret $AI_OPS_SECRET"; finish; fi
    open_maas
    account_token "$AI_OPS_ACCOUNT" "$AI_OPS_NS"
    code=$(request_key "$AI_OPS_SUBSCRIPTION" "$AI_OPS_ACCOUNT" openshift-lightspeed 90d false) || code=none
    [[ $code == 201 ]] && id=$(jq -re .id "$work/answer") ||
        stop FAIL "The account $AI_OPS_ACCOUNT got no API key (status $code)" "Run: ./deployment/deploy.sh validate --component platform-model-publication"
    # The patch keeps the annotation through which the Operator watches the Secret. The files stay in the private directory $work.
    if jq -ce --arg name "$AI_OPS_SECRET" --arg ns "$AI_OPS_NS" --arg label "$MARKER" --arg subscription "$AI_OPS_SUBSCRIPTION" 'select(.subscription == $subscription)
        | {apiVersion: "v1", kind: "Secret", type: "Opaque", metadata: {name: $name, namespace: $ns, labels: {"app.kubernetes.io/managed-by": $label},
            annotations: {"rhai-demo/api-key-id": .id, "rhai-demo/api-key-expires": (.expiresAt | strings | .[0:10])}}, data: {apitoken: (.key | strings | @base64)}}' "$work/answer" >"$work/secret" &&
        (guard) && if [[ $state == absent ]]; then oc --request-timeout=15s create -f - <"$work/secret" >/dev/null 2>"$work/error"; else
            oc --request-timeout=15s patch secret "$AI_OPS_SECRET" -n "$AI_OPS_NS" --type=merge --patch-file="$work/secret" >/dev/null 2>"$work/error"; fi; then
        report PASS "Lightspeed has a key of the subscription $AI_OPS_SUBSCRIPTION for 90 days"
    else
        (revoke_key "$id" "$AI_OPS_ACCOUNT") || true
        stop FAIL "The new key could not be stored, so Lightspeed does not have it" "Check permissions and the subscription $AI_OPS_SUBSCRIPTION, then rerun."
    fi
    rm -f "$work/answer" "$work/secret"
    # The former key may have ended by itself. Then there is nothing to revoke.
    if [[ $state == expiring ]]; then (revoke_key "$old" "$AI_OPS_ACCOUNT") || report INFO "The former key stays valid until $day"; fi
    finish
}

# No status shows when the key ends, or whether a part that sends conversations to Red Hat is running.
validate_ai_ops_lightspeed() {
    local found state day name parts
    found=$(ai_ops_key) || found=unreadable
    read -r state _ day <<<"$found"
    case "$state" in
        current) report PASS "Lightspeed has a key until $day" ;;
        expiring) report INFO "The key of Lightspeed ends on $day" "Deploy its stage again. That replaces the key and restarts Lightspeed." ;;
        unreadable) report PENDING "The key of Lightspeed could not be read" "Resolve access, then rerun." ;;
        *) report FAIL "Lightspeed has no valid key of its own ($state)" "Deploy its stage again." ;;
    esac
    # The Operator adds a container with this name to each of them when it may send feedback, transcripts or traces.
    for name in lightspeed-app-server lightspeed-otel-collector; do
        parts=$(read_resource Deployment.v1.apps "$name" "$AI_OPS_NS" | jq -r 'if . == null then "absent" else [.spec.template.spec.containers[] | "\(.name) \(.image)"] | join(" ") end') || parts=""
        case "$parts" in
            "" | absent) report PENDING "The Deployment $name could not be checked for data collection" "Inspect: oc describe olsconfig cluster" ;;
            *dataverse*) report FAIL "$name sends data to Red Hat" "Nobody should use Lightspeed now. Compare spec.ols.userDataCollection of the OLSConfig with Git." ;;
            *) report PASS "$name runs without the exporter that sends conversations to Red Hat" ;;
        esac
    done
    finish
}

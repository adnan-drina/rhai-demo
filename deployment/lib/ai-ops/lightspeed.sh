#!/usr/bin/env bash
# The key with which OpenShift Lightspeed calls the approved model.
# Source it. A step carries the ID of its component, and commands/step.sh runs it. The README of the component says why it is needed.
AI_OPS_NS=openshift-lightspeed AI_OPS_ACCOUNT=lightspeed-model-access AI_OPS_SECRET=maas-api-key AI_OPS_SUBSCRIPTION=lightspeed

# Give Lightspeed its own key of Models-as-a-Service. MaaS creates keys only through its API, and Git holds no credentials.
# Side effects: if the Secret is absent, one API key of the subscription lightspeed for 90 days, the default maximum of MaaS, and the Secret.
# A rerun keeps the key and does not test it.
configure_ai_ops_lightspeed() {
    local found code id
    found=$(read_resource Secret "$AI_OPS_SECRET" "$AI_OPS_NS") || stop FAIL "The key of Lightspeed could not be read" "Resolve access, then rerun. Nothing was changed."
    if [[ $found != null ]]; then
        jq -e --arg label "$MARKER" '.metadata.labels["app.kubernetes.io/managed-by"] == $label and (.data.apitoken // "") != ""' <<<"$found" >/dev/null ||
            stop FAIL "The Secret $AI_OPS_SECRET in $AI_OPS_NS was not created by this command" "Its owner has to remove it first. Nothing was changed."
        report PASS "Lightspeed keeps its key, which ends on $(jq -r '.metadata.annotations["rhai-demo/api-key-expires"] // "an unknown day"' <<<"$found") at the latest"
        finish
    fi
    if [[ ${1:-} == --plan ]]; then report INFO "Would create a key of the subscription $AI_OPS_SUBSCRIPTION for 90 days and the Secret $AI_OPS_SECRET"; finish; fi
    open_maas
    account_token "$AI_OPS_ACCOUNT" "$AI_OPS_NS"
    code=$(request_key "$AI_OPS_SUBSCRIPTION" "$AI_OPS_ACCOUNT" openshift-lightspeed 90d false) || code=none
    [[ $code == 201 ]] && id=$(jq -re .id "$work/answer") ||
        stop FAIL "The account $AI_OPS_ACCOUNT got no API key (status $code)" "Run: ./deployment/deploy.sh validate --component platform-model-publication"
    # The files stay in the private directory $work.
    if jq -ce --arg name "$AI_OPS_SECRET" --arg ns "$AI_OPS_NS" --arg label "$MARKER" --arg subscription "$AI_OPS_SUBSCRIPTION" 'select(.subscription == $subscription)
        | {apiVersion: "v1", kind: "Secret", type: "Opaque", metadata: {name: $name, namespace: $ns, labels: {"app.kubernetes.io/managed-by": $label},
            annotations: {"rhai-demo/api-key-id": .id, "rhai-demo/api-key-expires": (.expiresAt | strings | .[0:10])}}, data: {apitoken: (.key | strings | @base64)}}' "$work/answer" >"$work/secret" &&
        (guard) && oc --request-timeout=15s create -f - <"$work/secret" >/dev/null 2>"$work/error"; then
        report PASS "Lightspeed has a key of the subscription $AI_OPS_SUBSCRIPTION for 90 days"
    else
        (revoke_key "$id" "$AI_OPS_ACCOUNT") || true
        stop FAIL "The new key could not be stored, so Lightspeed does not have it" "Check permissions and the subscription $AI_OPS_SUBSCRIPTION, then rerun."
    fi
    rm -f "$work/answer" "$work/secret"
    finish
}

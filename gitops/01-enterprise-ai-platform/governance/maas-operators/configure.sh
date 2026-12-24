#!/usr/bin/env bash
# Turn on TLS for Authorino and the Connectivity Link pages in the web console. Normally called by the shared deploy.sh, after the Operator is ready.
# Usage: configure.sh [--plan]
# Side effects: asks OpenShift for a certificate for Authorino and sets its TLS fields. The Kuadrant Operator creates both resources, so they are
#   not manifests. Adds one entry to the console Operator’s list of enabled plugins, which several Operators share.
# Changes nothing on a rerun. Exit codes: 0 done, 1 failed.
set -euo pipefail
here=$(dirname "${BASH_SOURCE[0]}")
# shellcheck source=../../../../deployment/scripts/components.sh
source "$here/../../../../deployment/scripts/components.sh"
PLUGIN=kuadrant-console-plugin
KUADRANT=kuadrant-system SERVICE=authorino-authorino-authorization CERTIFICATE=authorino-server-cert
guard
# The gateway sends each caller’s token to Authorino, so that connection needs TLS.
tls='{"spec": {"listener": {"tls": {"enabled": true, "certSecretRef": {"name": "'$CERTIFICATE'"}}}, "oidcServer": {"tls": {"enabled": false}}}}'
authorino_exists() { [[ $(read_resource Service "$SERVICE" "$KUADRANT") != null && $(read_resource Authorino.v1beta1.operator.authorino.kuadrant.io authorino "$KUADRANT") != null ]]; }
certificate_exists() { [[ $(read_resource Secret "$CERTIFICATE" "$KUADRANT" | jq -r 'if . == null then "null" else "present" end') == present ]]; }
if [[ ${1:-} == --plan ]]; then
    tls=$(read_resource Authorino.v1beta1.operator.authorino.kuadrant.io authorino "$KUADRANT" | jq -r '.spec.listener.tls.enabled // false') || stop FAIL "Authorino could not be read" "Resolve access, then rerun."
    [[ $tls == true ]] || report INFO "Would turn on TLS for Authorino"
    [[ $(plugin_state) == enabled ]] || report INFO "Would enable the console plugin $PLUGIN"
else
    wait_for authorino_exists || stop FAIL "Kuadrant did not create Authorino" "Inspect: oc describe kuadrant kuadrant -n $KUADRANT"
    if ! certificate_exists; then
        guard
        oc --request-timeout=15s annotate service "$SERVICE" -n "$KUADRANT" "service.beta.openshift.io/serving-cert-secret-name=$CERTIFICATE" --overwrite >/dev/null 2>"$work/error" ||
            stop FAIL "The certificate for Authorino could not be requested" "Check permissions, then rerun."
        wait_for certificate_exists || stop FAIL "OpenShift did not issue the certificate for Authorino" "Inspect: oc describe service $SERVICE -n $KUADRANT"
    fi
    if ! read_resource Authorino.v1beta1.operator.authorino.kuadrant.io authorino "$KUADRANT" | jq -e --arg name "$CERTIFICATE" '.spec.listener.tls | .enabled and .certSecretRef.name == $name' >/dev/null; then
        guard
        oc --request-timeout=15s patch authorinos.operator.authorino.kuadrant.io authorino -n "$KUADRANT" --type merge -p "$tls" >/dev/null 2>"$work/error" ||
            stop FAIL "TLS for Authorino could not be turned on" "Check permissions, then rerun."
    fi
    report PASS "Authorino uses TLS"
    enable_plugin
fi
finish

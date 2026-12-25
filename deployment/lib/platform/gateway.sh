#!/usr/bin/env bash
# The gateways for models: TLS for Authorino, the console plugin and the authentication of callers.
# Source it. A step carries the ID of its component, and commands/step.sh runs it. The README of the component says why it is needed.

PLUGIN=kuadrant-console-plugin
SERVICE_CA=/var/run/secrets/kubernetes.io/serviceaccount/service-ca.crt
# Turn on TLS for Authorino and the Connectivity Link pages in the web console.
# Side effects: asks OpenShift for a certificate for Authorino and sets its TLS fields. The Kuadrant Operator creates both resources, so they are
#   not manifests. Also sets Red Hat’s two variables for Models-as-a-Service on the Deployment of Authorino, which restarts it once.
#   Adds one entry to the console Operator’s list of enabled plugins, which several Operators share. Changes nothing on a rerun.
configure_platform_maas_operators() {
    KUADRANT=kuadrant-system SERVICE=authorino-authorino-authorization CERTIFICATE=authorino-server-cert
    # The gateway sends each caller’s token to Authorino, so that connection needs TLS.
    tls='{"spec": {"listener": {"tls": {"enabled": true, "certSecretRef": {"name": "'$CERTIFICATE'"}}}, "oidcServer": {"tls": {"enabled": false}}}}'
    authorino_exists() { [[ $(read_resource Service "$SERVICE" "$KUADRANT") != null && $(read_resource Deployment.v1.apps authorino "$KUADRANT") != null && $(read_resource Authorino.v1beta1.operator.authorino.kuadrant.io authorino "$KUADRANT") != null ]]; }
    certificate_exists() { [[ $(read_resource Secret "$CERTIFICATE" "$KUADRANT" | jq -r 'if . == null then "null" else "present" end') == present ]]; }
    if [[ ${1:-} == --plan ]]; then
        tls=$(read_resource Authorino.v1beta1.operator.authorino.kuadrant.io authorino "$KUADRANT" | jq -r '.spec.listener.tls.enabled // false') || stop FAIL "Authorino could not be read" "Resolve access, then rerun."
        [[ $tls == true ]] || report INFO "Would turn on TLS for Authorino"
        report INFO "Would let Authorino trust the certificates of OpenShift services, which restarts it the first time"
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
        guard
        oc --request-timeout=15s set env deployment/authorino -n "$KUADRANT" "SSL_CERT_FILE=$SERVICE_CA" "REQUESTS_CA_BUNDLE=$SERVICE_CA" >/dev/null 2>"$work/error" ||
            stop FAIL "Authorino could not be told to trust the certificates of OpenShift services" "Check permissions, then rerun."
        report PASS "Authorino uses TLS and is set to trust the certificates of OpenShift services"
        enable_plugin
    fi
    finish
}

# TLS for Authorino, the reach of the inference gateway and the web console plugin. Red Hat’s procedure sets the first and the last outside Git.
# Policies follow after OpenShift AI Core. platform-inference-services checks that the gateway enforces them.
validate_platform_maas_operators() {
    tls=$(read_resource Authorino.v1beta1.operator.authorino.kuadrant.io authorino kuadrant-system | jq -r '.spec.listener.tls.enabled // false') || tls=unreadable
    if [[ $tls == true ]]; then report PASS "Authorino uses TLS"; else report PENDING "Authorino does not use TLS ($tls)" "Deploy its stage again."; fi
    check_ready Authorino Authorino.v1beta1.operator.authorino.kuadrant.io authorino kuadrant-system
    type=$(read_resource Service openshift-ai-inference-openshift-ai-inference openshift-ingress | jq -r '.spec.type // "absent"') || type=unreadable
    case "$type" in
        ClusterIP) report PASS "The inference gateway is reachable only inside the cluster" ;;
        absent | unreadable) report PENDING "The service of the inference gateway is $type" "Inspect: oc describe gateway openshift-ai-inference -n openshift-ingress" ;;
        *) report FAIL "The inference gateway is exposed through a $type service" "Restore inference-gateway-options.yaml before a model uses it." ;;
    esac
    check_plugin "the deployment of its stage"
    finish
}

# The inference gateway authenticates callers. OpenShift AI creates that policy, so no resource in Git reports on it.
validate_platform_inference_services() {
    # OpenShift AI adds the policy during the Core deployment. Connectivity Link reports it as enforced only once a route uses the gateway.
    policy=$(read_resource AuthPolicy.v1.kuadrant.io openshift-ai-inference-authn openshift-ingress) || policy=unreadable
    routes=$(read_list HTTPRoute.v1.gateway.networking.k8s.io | jq '[.items[] | select(any(.spec.parentRefs[]?; .name == "openshift-ai-inference"))] | length') || routes=unreadable
    if [[ $policy == unreadable || $routes == unreadable ]]; then report PENDING "The gateway’s policy and routes could not be read" "Resolve access, then rerun."
    elif [[ $policy != null ]] && ((routes)); then check_ready "Authentication on the inference gateway" AuthPolicy.v1.kuadrant.io openshift-ai-inference-authn openshift-ingress Enforced
    elif [[ $policy != null ]]; then report PENDING "No route uses the inference gateway, so its authentication is unproven" "Prove it with a test route before the first model. See BACKLOG.md."
    elif ((routes)); then report FAIL "The inference gateway serves $routes route(s) without authentication" "Stop the models with ./deployment/deploy.sh gpu pause. Then inspect: oc get authpolicy -n openshift-ingress"
    else report PENDING "OpenShift AI has not added its authentication to the inference gateway" "Run: ./deployment/deploy.sh validate --component platform-rhoai-core Then inspect: oc get authpolicy -n openshift-ingress"; fi
    finish
}

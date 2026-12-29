#!/usr/bin/env bash
# The gateways for models: TLS for Authorino, the console plugin, the authentication of callers and test calls through Models-as-a-Service.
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
    authorino_exists() { exists Service "$SERVICE" "$KUADRANT" && exists Deployment.v1.apps authorino "$KUADRANT" && exists Authorino.v1beta1.operator.authorino.kuadrant.io authorino "$KUADRANT"; }
    certificate_exists() { exists Secret "$CERTIFICATE" "$KUADRANT"; }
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

# Git describes the load balancer that exists. OpenShift would replace it for another type or scope, and Argo CD takes over the default ingress controller by itself.
preflight_platform_maas_operators() {
    local found
    found=$({ desired platform-maas-operators | jq -c 'select(.kind == "IngressController") | .spec'
        read_resource IngressController.v1.operator.openshift.io default openshift-ingress-operator | jq -c '.status // {}'; } |
        jq -rs 'map(.endpointPublishingStrategy | [.type, .loadBalancer.scope, .loadBalancer.providerParameters.type, .loadBalancer.providerParameters.aws.type])
            | if .[0] == .[1] then "same" else "\(.[1] | map(. // "none") | join(" "))" end') || stop PENDING "The default ingress controller could not be compared with Git" "Resolve access, then rerun."
    if [[ $found == same ]]; then report PASS "Git describes the load balancer of the default ingress controller"; else
        report FAIL "The load balancer of the default ingress controller is another one than in Git: $found" "Do not deploy, because OpenShift would replace it. Ask the owner."; fi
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

# Before the first model, show that the inference gateway enforces its authentication. Connectivity Link reports that only once a route uses the gateway.
# Side effects: creates the route authentication-check in private-models if there is no model and no other route. It has no service behind it, so it serves nothing.
#   The step of the first model removes it. Until then the validation reads what Connectivity Link reports.
CHECK_ROUTE=authentication-check
gateway_routes() { read_list HTTPRoute.v1.gateway.networking.k8s.io | jq '[.items[] | select(any(.spec.parentRefs[]?; .name == "openshift-ai-inference"))] | length'; }
configure_platform_inference_services() {
    local routes model
    if [[ ${1:-} == --plan ]]; then report INFO "Would check the authentication of the inference gateway with a temporary route, before the first model"; finish; fi
    routes=$(gateway_routes) && model=$(read_resource LLMInferenceService.v1alpha2.serving.kserve.io qwen3-8-27b private-models) ||
        stop PENDING "The routes of the inference gateway could not be read" "Resolve access, then rerun."
    if ((routes)) || [[ $model != null ]]; then finish; fi
    jq -nc --arg name "$CHECK_ROUTE" '{apiVersion: "gateway.networking.k8s.io/v1", kind: "HTTPRoute",
        metadata: {name: $name, namespace: "private-models", labels: {"app.kubernetes.io/managed-by": "rhai-demo"}},
        spec: {parentRefs: [{name: "openshift-ai-inference", namespace: "openshift-ingress"}],
            rules: [{matches: [{path: {type: "PathPrefix", value: "/\($name)"}}], backendRefs: [{name: $name, port: 80}]}]}}' >"$work/route"
    apply "$work/route" HTTPRoute
    report PASS "A temporary route shows whether the inference gateway enforces its authentication"
    finish
}

# The inference gateway authenticates callers. OpenShift AI creates that policy, so no resource in Git reports on it.
# With --deployed, a stopped model may leave the gateway without a route.
validate_platform_inference_services() {
    # OpenShift AI adds the policy during the Core deployment. Connectivity Link reports it as enforced only once a route uses the gateway.
    policy=$(read_resource AuthPolicy.v1.kuadrant.io openshift-ai-inference-authn openshift-ingress) || policy=unreadable
    routes=$(gateway_routes) || routes=unreadable
    if [[ $policy == unreadable || $routes == unreadable ]]; then report PENDING "The gateway’s policy and routes could not be read" "Resolve access, then rerun."
    elif [[ $policy != null ]] && ((routes)); then check_ready "Authentication on the inference gateway" AuthPolicy.v1.kuadrant.io openshift-ai-inference-authn openshift-ingress Enforced
    elif [[ $policy != null && $(model_gateway) == "$MAAS_GATEWAY" ]]; then report PASS "No route uses the inference gateway, because the model moved to Models-as-a-Service"
    elif [[ $policy != null && ${1:-} == --deployed && $(stopped_models) == *'"private-models/qwen3-8-27b"'* ]]; then report INFO "No route uses the inference gateway, because its model is stopped"
    elif [[ $policy != null ]]; then report PENDING "No route uses the inference gateway, so its authentication is unproven" "Deploy its stage again."
    elif ((routes)); then report FAIL "The inference gateway serves $routes route(s) without authentication" "Stop the models with ./deployment/deploy.sh gpu pause. Then inspect: oc get authpolicy -n openshift-ingress"
    else report PENDING "OpenShift AI has not added its authentication to the inference gateway" "Run: ./deployment/deploy.sh validate --component platform-rhoai-core Then inspect: oc get authpolicy -n openshift-ingress"; fi
    finish
}

# ---- Calls through Models-as-a-Service, for functional tests and the qualification. They use the public address, as every client does. ----
MAAS_GATEWAY=maas-default-gateway MAAS_NS=models-as-a-service CHECKS=platform-checks
# model_gateway [<model>]: the gateway that the model uses now, by default the promoted Qwen, or nothing if it does not exist.
model_gateway() { read_resource LLMInferenceService.v1alpha2.serving.kserve.io "${1:-qwen3-8-27b}" private-models | jq -r '.spec.router.gateway.refs[0].name // ""'; }
# account_token <service account> [<project>]: write the header with its token to a protected file, not to a command line.
account_token() {
    { printf 'Authorization: Bearer '; oc --request-timeout=15s create token "$1" -n "${2:-private-models}" --duration=10m; } >"$work/$1" 2>"$work/error" ||
        stop FAIL "No token for $1" "Check permissions, then rerun."
}
# open_maas: find the public address, which OpenShift assigned. It is private, so no message contains it.
open_maas() {
    maas=$(read_resource Route.v1.route.openshift.io maas openshift-ingress | jq -re '.status.ingress[0].host') ||
        stop FAIL "Models-as-a-Service has no public address" "Run: ./deployment/deploy.sh validate --component platform-maas-operators"
}
# call_maas <path> <header file or ""> [<curl option>...]: write the answer to $work/answer and print the status code.
call_maas() {
    local path=$1 header=$2 args=()
    shift 2
    [[ -z $header ]] || args=(--header "@$header")
    curl --silent --max-time "${CALL_SECONDS:-30}" --output "$work/answer" --write-out '%{http_code}' ${args[@]+"${args[@]}"} "$@" "https://$maas$path"
}
# request_key <subscription> [<service account> <name> <duration> <ephemeral>]: ask for an API key and print the status code. Needs account_token.
# By default a key of the check account that ends after 10 minutes. MaaS removes ephemeral keys itself, but they last an hour at most.
request_key() {
    call_maas /maas-api/v1/api-keys "$work/${2:-model-checks}" --request POST --header "Content-Type: application/json" \
        --data '{"name": "'"${3:-functional-test}"'", "subscription": "'"$1"'", "expiresIn": "'"${4:-10m}"'", "ephemeral": '"${5:-true}"'}'
}
# evaluator_subscription <model>: the one subscription that gives the account of the automated qualification this model. Whoever publishes a model sets that budget.
evaluator_subscription() {
    read_list MaaSSubscription.v1alpha1.maas.opendatahub.io | jq -re --arg model "$1" '[.items[] | select(any(.spec.owner.users[]?; . == "system:serviceaccount:model-evaluation:model-evaluator")
        and any(.spec.modelRefs[]?; .namespace == "private-models" and .name == $model)) | .metadata.name] | if length == 1 then .[0] else empty end'
}
# create_key <name>: write the header with a new key to the protected file $work/<name> and set $key_id. Needs account_token.
create_key() { # create_key <name> [<subscription> <service account>]
    local code
    code=$(request_key "${2:-$CHECKS}" "${3:-model-checks}") || code=none
    [[ $code == 201 ]] && key_id=$(jq -re .id "$work/answer") && jq -re '"Authorization: Bearer \(.key | strings)"' "$work/answer" >"$work/$1" ||
        stop FAIL "The account ${3:-model-checks} got no API key (status $code)" "Inspect: oc get maassubscriptions,maasauthpolicies -n $MAAS_NS"
    rm -f "$work/answer"
}
# revoke_key <ID> [<service account>]. Afterwards $key_id is empty if it named this key, so nothing revokes it twice.
revoke_key() {
    local code
    code=$(call_maas "/maas-api/v1/api-keys/$1" "$work/${2:-model-checks}" --request DELETE) || code=none
    [[ $code == 200 ]] || stop FAIL "The API key could not be revoked (status $code)" "It ends by itself when its time is over. Inspect: oc logs deployment/maas-api -n redhat-ai-gateway-infra"
    [[ ${key_id:-} != "$1" ]] || key_id=""
}

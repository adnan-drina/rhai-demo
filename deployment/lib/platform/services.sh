#!/usr/bin/env bash
# Object storage, monitoring, MLflow, EvalHub and the database of Models-as-a-Service.
# Source it. A step carries the ID of its component, and commands/step.sh runs it. The README of the component says why it is needed.

# Turn on the storage pages in the web console.
# Side effects: adds one entry to the console Operator’s list of enabled plugins, which several Operators share. Changes nothing on a rerun.
configure_platform_object_storage() {
    local PLUGIN=odf-console
    if [[ ${1:-} == --plan ]]; then
        [[ $(plugin_state) == enabled ]] || report INFO "Would enable the console plugin $PLUGIN"
    else
        enable_plugin
    fi
    finish
}

# The web console plugin, which no resource in Git reports.
validate_platform_object_storage() {
    local PLUGIN=odf-console
    check_plugin "the deployment of its stage"
    finish
}

# What the monitoring settings produce: volumes, the telemetry that OpenShift AI creates and the GPU metrics path. ConfigMaps report no result themselves.
validate_platform_observability() {
    check_ready "Cluster monitoring" ClusterOperator.v1.config.openshift.io monitoring "" Available
    for item in openshift-monitoring:prometheus-k8s openshift-monitoring:alertmanager-main \
        openshift-user-workload-monitoring:prometheus-user-workload openshift-user-workload-monitoring:thanos-ruler-user-workload; do
        namespace=${item%%:*} name=${item#*:}
        volumes=$(read_resource StatefulSet.v1.apps "$name" "$namespace" | jq '.spec.volumeClaimTemplates // [] | length') || volumes=0
        if ((volumes)); then report PASS "$name keeps its data on a volume"; else
            report PENDING "$name has no volume yet" "OpenShift replaces the pods one by one. Allow a few minutes. Inspect: oc describe clusteroperator monitoring"; fi
    done
    for type in MonitoringStackAvailable ThanosQuerierAvailable TempoAvailable OpenTelemetryCollectorAvailable PersesAvailable; do
        check_ready "OpenShift AI telemetry" Monitoring.v1alpha1.services.platform.opendatahub.io default-monitoring "" "$type"
    done
    # The OpenTelemetry Operator looks for cert-manager only when it starts, before OpenShift AI lets it use cert-manager.
    if read_resource Monitoring.v1alpha1.services.platform.opendatahub.io default-monitoring | jq -e 'any(.status.conditions[]?; .message // "" | contains("cert-manager is not available"))' >/dev/null; then
        report PENDING "The OpenTelemetry Operator started before it could use cert-manager" "Restart its pods once, after approval. See gitops/platform/components/observability-operators/README.md#operations."; fi
    if [[ $(read_resource ServiceMonitor.v1.monitoring.coreos.com nvidia-dcgm-exporter nvidia-gpu-operator) != null ]]; then report PASS "GPU metrics have a monitoring target"; else
        report PENDING "GPU metrics have no monitoring target" "Inspect: oc get servicemonitors -n nvidia-gpu-operator"; fi
    # OBS-1 allows the Operators without confirmed support until this day. See components/observability-operators/README.md.
    if [[ $(date +%Y%m%d) > 20270124 ]]; then report FAIL "The exception OBS-1 for tracing has expired" "Upgrade to a supported release, or ask the owner for a new decision."; else
        report INFO "Tracing runs under the exception OBS-1 until 2027-01-24, with synthetic data only"; fi
    finish
}

# Create the credentials of the MLflow database.
# Side effects: creates one Secret if it does not exist. It is not a manifest, because Git holds no credentials.
configure_platform_mlflow() {
    ensure_database redhat-ods-applications mlflow-database mlflow "${1:-}"
    finish
}

# Create the credentials of the EvalHub database.
# Side effects: creates one Secret if it does not exist. It is not a manifest, because Git holds no credentials.
configure_platform_evaluation() {
    ensure_database evalhub evalhub-database evalhub "${1:-}"
    finish
}

# EvalHub activated each selected provider and collection and prepared the evaluation project. Its own status does not say so.
validate_platform_evaluation() {
    missing=$(read_resource EvalHub.v1.trustyai.opendatahub.io evalhub evalhub |
        jq -r '((.spec.providers - (.status.activeProviders // [])) + (.spec.collections - (.status.activeCollections // []))) | join(", ")') || missing=unreadable
    if [[ -z $missing ]]; then report PASS "Every selected provider and collection is active"; else
        report PENDING "Providers or collections are not active: $missing" "Inspect: oc describe evalhub evalhub -n evalhub"; fi
    # EvalHub binds its service account in every project with the tenant label.
    bindings=$(read_list RoleBinding.v1.rbac.authorization.k8s.io model-evaluation | jq '[.items[] | select(any(.subjects[]?; .kind == "ServiceAccount" and .namespace == "evalhub"))] | length') || bindings=0
    if ((bindings)); then report PASS "EvalHub has prepared the project model-evaluation"; else
        report PENDING "EvalHub has not prepared the project model-evaluation" "Check its label evalhub.trustyai.opendatahub.io/tenant."; fi
    finish
}

# maas_connection: whether maas-api gets the connection of its database: "present", "absent" or "different". An empty value never counts as present.
maas_connection() {
    local database connection
    database=$(read_resource Secret maas-database maas-database) && connection=$(read_resource Secret maas-db-config redhat-ai-gateway-infra) || return 1
    # Both go through a pipe, because arguments are visible to other processes.
    printf '%s\n' "$database" "$connection" | jq -rs 'if .[1] == null then "absent"
        elif (.[0].data.uri // "") != "" and .[1].data.DB_CONNECTION_URL == .[0].data.uri then "present" else "different" end'
}
MAAS_DIFFERENT="The Secret maas-db-config in redhat-ai-gateway-infra does not match the credentials in maas-database, or those are gone"

# Create the credentials of the database of Models-as-a-Service and hand the connection to maas-api, before OpenShift AI starts it.
# Side effects: creates two Secrets if they do not exist. They are not manifests, because Git holds no credentials.
configure_platform_maas() {
    # Before anything is created: a connection without its credentials means that a database was in use.
    state=$(maas_connection) || stop FAIL "The database connection of maas-api could not be read" "Resolve access, then rerun."
    [[ $state != different ]] || stop FAIL "$MAAS_DIFFERENT" "See Recovery in the README of the component. Nothing was changed."
    ensure_database maas-database maas-database maas "${1:-}" require
    if [[ $state == present ]]; then report PASS "maas-api has the connection to its database"
    elif [[ ${1:-} == --plan ]]; then report INFO "Would create the Secret maas-db-config for maas-api"
    else
        guard
        read_resource Secret maas-database maas-database | jq -c '{apiVersion: "v1", kind: "Secret", type: "Opaque",
            metadata: {name: "maas-db-config", namespace: "redhat-ai-gateway-infra", labels: {"app.kubernetes.io/managed-by": "rhai-demo"}}, data: {DB_CONNECTION_URL: (.data.uri // empty)}}' |
            oc --request-timeout=15s create -f - >/dev/null 2>"$work/error" || stop FAIL "The Secret maas-db-config could not be created" "Check permissions, then rerun."
        report PASS "Created the Secret maas-db-config for maas-api"
    fi
    finish
}

# No status shows that the credentials are complete and that maas-api gets the same ones.
validate_platform_maas() {
    ensure_database maas-database maas-database maas --plan require
    state=$(maas_connection) || state=unreadable
    case "$state" in
        present) report PASS "maas-api has the connection to its database" ;;
        different) report FAIL "$MAAS_DIFFERENT" "See Recovery in the README of the component." ;;
        *) report PENDING "maas-api has no connection to its database ($state)" "Deploy its stage again." ;;
    esac
    finish
}

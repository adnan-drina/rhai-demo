#!/usr/bin/env bash
# Object storage, monitoring, usage logs, MLflow, EvalHub and the database of Models-as-a-Service.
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

# usage_logs_storage: the Secret in which Loki reads its bucket, built from what the claim generated. Holds credentials. Nothing until the claim is bound.
usage_logs_storage() {
    local settings keys
    settings=$(read_resource ConfigMap maas-usage-logs redhat-ods-monitoring) && keys=$(read_resource Secret maas-usage-logs redhat-ods-monitoring) || return 1
    # Both go through a pipe, because arguments are visible to other processes.
    printf '%s\n' "$settings" "$keys" | jq -sc '. as [$settings, $keys] | select($settings != null and $keys != null)
        | select([$settings.data.BUCKET_HOST, $settings.data.BUCKET_PORT, $settings.data.BUCKET_NAME, $keys.data.AWS_ACCESS_KEY_ID, $keys.data.AWS_SECRET_ACCESS_KEY] | all(. // "" | . != ""))
        | {apiVersion: "v1", kind: "Secret", type: "Opaque", metadata: {name: "maas-usage-logs-storage", namespace: "redhat-ods-monitoring", labels: {"app.kubernetes.io/managed-by": "rhai-demo"}},
           data: ({access_key_id: $keys.data.AWS_ACCESS_KEY_ID, access_key_secret: $keys.data.AWS_SECRET_ACCESS_KEY}
             + ({bucketnames: $settings.data.BUCKET_NAME, endpoint: "https://\($settings.data.BUCKET_HOST):\($settings.data.BUCKET_PORT)",
                 region: "us-east-1", insecure: "false", s3ForcePathStyle: "true"} | map_values(@base64)))}'
}
# usage_logs_state: pending while the claim is not bound, then absent, current or different. Sets $storage, which holds credentials.
usage_logs_state() {
    local found
    storage=$(usage_logs_storage) && found=$(read_resource Secret maas-usage-logs-storage redhat-ods-monitoring) || return 1
    [[ -n $storage ]] || { state=pending; return; }
    state=$(printf '%s\n' "$found" "$storage" | jq -sr 'if .[0] == null then "absent" elif .[0].data == .[1].data then "current" else "different" end')
}
usage_logs_bucket() { desired platform-observability-operators | jq -e 'select(.kind == "ObjectBucketClaim")' >/dev/null; }

# Hand the bucket for usage logs to Loki, in the stage that selects it.
# Side effects: creates one Secret if it does not exist. It is not a manifest, because Git holds no credentials.
configure_platform_observability_operators() {
    usage_logs_bucket || finish
    if [[ ${1:-} == --plan ]]; then report INFO "Would create the Secret maas-usage-logs-storage if it does not exist"; finish; fi
    bucket_ready() { usage_logs_state && [[ $state != pending ]]; }
    wait_for bucket_ready || stop PENDING "The bucket maas-usage-logs is not ready" "Inspect: oc describe objectbucketclaim maas-usage-logs -n redhat-ods-monitoring"
    # Validation then reports it, so a person reviews it.
    if [[ $state != absent ]]; then report INFO "The Secret maas-usage-logs-storage exists and stays unchanged"; finish; fi
    guard
    printf '%s' "$storage" | oc --request-timeout=15s create -f - >/dev/null 2>"$work/error" || stop FAIL "The Secret maas-usage-logs-storage could not be created" "Check permissions, then rerun."
    report PASS "Created the Secret maas-usage-logs-storage"
    finish
}

# No status shows that the Secret for Loki matches its bucket.
validate_platform_observability_operators() {
    usage_logs_bucket || finish
    usage_logs_state || state=unreadable
    case "$state" in
        current) report PASS "Loki has the credentials of its bucket" ;;
        different) report FAIL "The Secret maas-usage-logs-storage does not match its bucket" "Compare it with the claim maas-usage-logs before you change either." ;;
        *) report PENDING "Loki has no credentials for its bucket ($state)" "Deploy its stage again." ;;
    esac
    finish
}

# Usage logs record who used which model. The tenant belongs to OpenShift AI, so Git cannot declare its settings. The demo has fictional users only.
TELEMETRY='{"enabled": true, "logs": {"captureOrganization": true, "captureUser": true}}'
usage_logs_on() { desired platform-rhoai-core | jq -e 'select(.kind == "DSCInitialization").spec.monitoring.usageLogs' >/dev/null; }
read_tenant() { read_resource MaasTenantConfig.v1alpha1.maas.opendatahub.io default-tenant models-as-a-service; }
# telemetry_state: absent, current or different. Fails if the tenant cannot be read, so a failed read never looks like a missing setting.
telemetry_state() {
    local tenant
    tenant=$(read_tenant) && [[ -n $tenant ]] || return 1
    jq -er --argjson want "$TELEMETRY" 'if . == null then "absent" elif (.spec.telemetry // {}) | contains($want) then "current" else "different" end' <<<"$tenant"
}

# The store of the usage logs reads its bucket over HTTPS and has to trust the CA of the cluster. OpenShift AI 3.6 has no setting for it.
USAGE_STORE_CA=openshift-service-ca.crt
# usage_store_ca: the CA that the store trusts, "none", or "absent" without a store.
usage_store_ca() {
    read_resource LokiStack.v1.loki.grafana.com data-science-usage-logs-lokistack redhat-ods-monitoring |
        jq -r 'if . == null then "absent" else .spec.storage.tls.caName // "none" end'
}

# The page Usage reads the store through this data source. Stage 10 creates it before the store has a certificate, so the Perses Operator cannot create its secret. Later its login is lost. See MAAS-4 in BACKLOG.md.
USAGE_SOURCE_CA=data-science-usage-logs-lokistack-gateway-ca-bundle
USAGE_SOURCE_LOGIN='{"spec": {"client": {"kubernetesAuth": {"enable": true}, "tls": {"enable": true, "caCert": {"type": "configmap", "name": "'$USAGE_SOURCE_CA'", "namespace": "redhat-ods-monitoring", "certPath": "service-ca.crt"}}}}}'
# usage_source_login: present, missing, or "absent" without a data source.
usage_source_login() {
    read_resource PersesDatasource.v1alpha2.perses.dev usage-logs-all redhat-ods-monitoring |
        jq -r 'if . == null then "absent" elif .spec.client then "present" else "missing" end'
}

# The two restarts of a first installation. The owner approved them on 2026-12-28 as an exception from the rule against automated recovery, so nothing else restarts
# anything. Each happens at most once: only if the symptom is there, and only if the pod started before the thing that it missed at its start.
# started_before <pods> <time>: any of these pods, from read_list, started before this time.
started_before() { jq -e --arg time "$2" '$time != "" and any(.items[]; .status.startTime != null and .status.startTime < $time)' <<<"$1" >/dev/null; }

# The OpenTelemetry Operator looks for cert-manager and its permission only when it starts, and OpenShift AI grants that permission later.
restart_opentelemetry() {
    local ns=openshift-opentelemetry-operator pods pod monitoring
    monitoring_known() {
        monitoring=$(read_resource Monitoring.v1alpha1.services.platform.opendatahub.io default-monitoring) &&
            state=$(jq -r '[.status.conditions[]?] as $all | if any($all[]; (.message // "") | contains("cert-manager is not available")) then "refused"
                elif any($all[]; .type == "Ready" and .status == "True") then "ready" else "" end' <<<"$monitoring") && [[ -n $state ]]
    }
    # Without an answer the check of the component goes on waiting and names the problem.
    if ! wait_for monitoring_known || [[ $state == ready ]]; then return; fi
    pods=$(read_list Pod "$ns") || stop PENDING "The OpenTelemetry Operator could not be read" "Resolve access, then rerun."
    if ! started_before "$pods" "$(jq -r .metadata.creationTimestamp <<<"$monitoring")"; then report INFO "The OpenTelemetry Operator was restarted already. OpenShift AI can need 17 minutes to try again"; return; fi
    operator_back() { read_list Deployment.v1.apps "$ns" | jq -e '(.items | length) > 0 and all(.items[]; (.status.availableReplicas // 0) >= .spec.replicas)' >/dev/null; }
    while read -r pod <&3; do
        guard
        oc --request-timeout=60s delete pod "$pod" -n "$ns" >/dev/null 2>"$work/error" || stop FAIL "The OpenTelemetry Operator could not be restarted" "Check permissions, then rerun."
        wait_for operator_back || stop PENDING "The OpenTelemetry Operator did not come back" "Inspect: oc get pods -n $ns"
    done 3< <(jq -r --arg time "$(jq -r .metadata.creationTimestamp <<<"$monitoring")" '.items[] | select(.status.startTime != null and .status.startTime < $time) | .metadata.name' <<<"$pods")
    report PASS "Restarted the OpenTelemetry Operator once, because it had not found cert-manager at its start"
}

# Gen AI Studio looks for MLflow only when it starts, and it starts first. Without a restart no trace of a Playground arrives, and nothing reports that.
restart_gen_ai_studio() {
    local ns=redhat-ods-applications pods since
    since=$(read_resource MLflow.v1.mlflow.opendatahub.io mlflow | jq -r '[.status.conditions[]? | select(.type == "Available" and .status == "True")][0].lastTransitionTime // ""') &&
        pods=$(read_list Pod "$ns" | jq '.items |= map(select(.metadata.labels.deployment == "gen-ai-ui"))') || stop PENDING "Gen AI Studio could not be read" "Resolve access, then rerun."
    started_before "$pods" "$since" || return 0
    oc --request-timeout=30s logs deployment/gen-ai-ui -n "$ns" 2>"$work/error" | grep 'trace route management disabled' >/dev/null || return 0
    guard
    oc --request-timeout=15s rollout restart deployment/gen-ai-ui -n "$ns" >/dev/null 2>"$work/error" || stop FAIL "Gen AI Studio could not be restarted" "Check permissions, then rerun."
    report PASS "Restarted Gen AI Studio once, because it had started before MLflow and left tracing off"
}

# Record the user and the organization of each request, let the store trust its bucket and let the page Usage reach the store, in the stage that turns usage logs on.
# Side effects: sets spec.telemetry of the default tenant of Models-as-a-Service, as Red Hat documents it, storage.tls.caName of the generated LokiStack, and the login of the generated data source usage-logs-all.
# In the earlier stages, the two restarts of a first installation.
# Changes nothing on a rerun.
configure_platform_rhoai_core() {
    if ! usage_logs_on; then
        if [[ ${1:-} == --plan ]]; then report INFO "Would restart the OpenTelemetry Operator and Gen AI Studio once, if they missed a dependency at their start"; finish; fi
        restart_opentelemetry
        restart_gen_ai_studio
        finish
    fi
    state=$(telemetry_state) || stop FAIL "The tenant of Models-as-a-Service could not be read" "Check the connection and permissions, then rerun. Nothing was changed."
    if [[ $state == current ]]; then report PASS "Usage logs record users and organizations"
    elif [[ ${1:-} == --plan ]]; then report INFO "Would record the user and the organization of each request in the usage logs"
    else
        [[ $state == different ]] || stop PENDING "Models-as-a-Service has no tenant yet" "Deploy its stage first."
        guard
        oc --request-timeout=15s patch maastenantconfigs.maas.opendatahub.io default-tenant -n models-as-a-service --type=merge \
            -p "{\"spec\": {\"telemetry\": $TELEMETRY}}" >/dev/null 2>"$work/error" || stop FAIL "The telemetry of the tenant could not be set" "Check permissions, then rerun."
        report PASS "Usage logs now record users and organizations"
    fi
    if [[ ${1:-} == --plan ]]; then
        [[ $(usage_store_ca) == "$USAGE_STORE_CA" ]] || report INFO "Would let the store of the usage logs trust the certificate of its bucket"
        [[ $(usage_source_login) == present ]] || report INFO "Would give the page Usage its login to the store"
        finish
    fi
    # OpenShift AI creates the store some time after the setting.
    store_exists() { state=$(usage_store_ca) && [[ $state != absent ]]; }
    wait_for store_exists || stop PENDING "OpenShift AI has not created the store of the usage logs" "Inspect: oc describe monitorings.services.platform.opendatahub.io default-monitoring"
    if [[ $state == "$USAGE_STORE_CA" ]]; then report PASS "The store of the usage logs trusts the certificate of its bucket"
    else
        guard
        oc --request-timeout=15s patch lokistacks.loki.grafana.com data-science-usage-logs-lokistack -n redhat-ods-monitoring --type=merge \
            -p "{\"spec\": {\"storage\": {\"tls\": {\"caName\": \"$USAGE_STORE_CA\"}}}}" >/dev/null 2>"$work/error" || stop FAIL "The certificate of the bucket could not be set" "Check permissions, then rerun."
        report PASS "The store of the usage logs now trusts the certificate of its bucket"
    fi
    # The Perses Operator needs the certificate of the store when it reads the login.
    source_ready() { exists ConfigMap "$USAGE_SOURCE_CA" redhat-ods-monitoring && state=$(usage_source_login) && [[ $state != absent ]]; }
    wait_for source_ready || stop PENDING "The page Usage has no data source, or the store has no certificate yet" "Inspect: oc get persesdatasources,configmaps -n redhat-ods-monitoring"
    if [[ $state == present ]]; then report PASS "The page Usage has its login to the store"; finish; fi
    guard
    oc --request-timeout=15s patch persesdatasources.v1alpha2.perses.dev usage-logs-all -n redhat-ods-monitoring --type=merge \
        -p "$USAGE_SOURCE_LOGIN" >/dev/null 2>"$work/error" || stop FAIL "The login of the page Usage could not be set" "Check permissions, then rerun."
    report PASS "The page Usage now has its login to the store"
    finish
}

# What OpenShift AI creates for usage logs, and whether Models-as-a-Service accepts it.
validate_platform_rhoai_core() {
    usage_logs_on || finish
    case "$(telemetry_state || echo unreadable)" in
        current) report PASS "Usage logs record users and organizations" ;;
        unreadable) report FAIL "The tenant of Models-as-a-Service could not be read" "Check the connection and permissions, then rerun." ;;
        *) report PENDING "Usage logs do not record users and organizations" "Deploy its stage again." ;;
    esac
    state=$(read_tenant | jq -r '[.status.conditions[]? | select(.type == "Degraded")][0] | if . == null then "not reported" else .status end') || state=unreadable
    if [[ $state == False ]]; then report PASS "The tenant of Models-as-a-Service reports no warning"; else
        report PENDING "The tenant of Models-as-a-Service reports a warning ($state)" "Inspect: oc describe maastenantconfig default-tenant -n models-as-a-service"; fi
    state=$(usage_store_ca) || state=unreadable
    if [[ $state == "$USAGE_STORE_CA" ]]; then report PASS "The store of the usage logs trusts the certificate of its bucket"; else
        report PENDING "The store of the usage logs does not trust the certificate of its bucket ($state)" "Deploy its stage again."; fi
    # The tenant reports ready without them.
    for item in "Usage dashboard:dashboard-4-maas-usage-logs-admin" "My Usage dashboard:dashboard-5-maas-usage-logs"; do
        check_ready "The ${item%%:*}" PersesDashboard.v1alpha2.perses.dev "${item#*:}" redhat-ods-monitoring Available
    done
    check_ready "The proxy that separates the usage of users" Deployment.v1.apps usage-logs-tenancy-proxy redhat-ods-monitoring Available
    finish
}

# What the monitoring settings produce: volumes and the GPU metrics path. ConfigMaps report no result themselves.
# DSCInitialization is ready only with the whole telemetry of OpenShift AI, and the shared validation of platform-rhoai-core reads that.
validate_platform_observability() {
    check_ready "Cluster monitoring" ClusterOperator.v1.config.openshift.io monitoring "" Available
    for item in openshift-monitoring:prometheus-k8s openshift-monitoring:alertmanager-main \
        openshift-user-workload-monitoring:prometheus-user-workload openshift-user-workload-monitoring:thanos-ruler-user-workload; do
        namespace=${item%%:*} name=${item#*:}
        volumes=$(read_resource StatefulSet.v1.apps "$name" "$namespace" | jq '.spec.volumeClaimTemplates // [] | length') || volumes=0
        if ((volumes)); then report PASS "$name keeps its data on a volume"; else
            report PENDING "$name has no volume yet" "OpenShift replaces the pods one by one. Allow a few minutes. Inspect: oc describe clusteroperator monitoring"; fi
    done
    if exists ServiceMonitor.v1.monitoring.coreos.com nvidia-dcgm-exporter nvidia-gpu-operator; then report PASS "GPU metrics have a monitoring target"; else
        report PENDING "GPU metrics have no monitoring target" "Inspect: oc get servicemonitors -n nvidia-gpu-operator"; fi
    # OBS-1 allows the Operators without confirmed support until this day. See components/observability-operators/README.md.
    # Afterwards it warns and does not fail, because a failure would stop every deployment, also of components without tracing.
    if [[ $(date +%Y%m%d) > 20270124 ]]; then report INFO "WARNING: the exception OBS-1 for tracing ended on 2027-01-24" "Upgrade to a supported release, or ask the owner for a new decision."; else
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

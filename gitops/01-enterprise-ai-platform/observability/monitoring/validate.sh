#!/usr/bin/env bash
# Check cluster monitoring, the telemetry of OpenShift AI, its trace storage and the GPU metrics path. Read-only.
# Usage: validate.sh [--readiness]   Both forms run the same checks. Normally called by the shared validate.sh.
# Exit codes: 0 passed, 1 failed, 2 pending.
set -euo pipefail
# shellcheck source=../../../../deployment/scripts/components.sh
source "$(dirname "${BASH_SOURCE[0]}")/../../../../deployment/scripts/components.sh"
guard
for item in openshift-monitoring:prometheus-k8s openshift-user-workload-monitoring:prometheus-user-workload; do
    namespace=${item%%:*} name=${item#*:}
    workloads=$(read_resource StatefulSet.v1.apps "$name" "$namespace" | jq -c '{items: [select(. != null)]}') || { report PENDING "$name could not be read" "Resolve access, then rerun."; continue; }
    if [[ $workloads == '{"items":[]}' ]]; then report PENDING "$name does not exist yet" "Allow a few minutes. Inspect: oc describe clusteroperator monitoring"; continue; fi
    check_workloads "$name" "[\"$name\"]" "$workloads" "$namespace"
    if jq -e '.items[0].spec.volumeClaimTemplates // [] | length > 0' <<<"$workloads" >/dev/null; then report PASS "$name keeps its metrics on a volume"; else
        report PENDING "$name has no volume yet" "OpenShift replaces the pods one by one. Allow a few minutes."; fi
done
for type in MonitoringStackAvailable ThanosQuerierAvailable TempoAvailable OpenTelemetryCollectorAvailable PersesAvailable; do
    check_ready "OpenShift AI telemetry" Monitoring.v1alpha1.services.platform.opendatahub.io default-monitoring "" "$type"
done
for plugin in monitoring distributed-tracing; do check_ready "The console page $plugin" UIPlugin.v1alpha1.observability.openshift.io "$plugin" "" Available; done
if [[ $(read_resource ServiceMonitor.v1.monitoring.coreos.com nvidia-dcgm-exporter nvidia-gpu-operator) != null ]]; then report PASS "GPU metrics have a monitoring target"; else
    report PENDING "GPU metrics have no monitoring target" "Inspect: oc get servicemonitors -n nvidia-gpu-operator"; fi
# OBS-1 allows the Operators without confirmed support until this day. See observability/operators/README.md.
if [[ $(date +%Y%m%d) > 20270124 ]]; then report FAIL "The exception OBS-1 for tracing has expired" "Upgrade to a supported release, or ask the owner for a new decision."; else
    report INFO "Tracing runs under the exception OBS-1 until 2027-01-24, with synthetic data only"; fi
finish

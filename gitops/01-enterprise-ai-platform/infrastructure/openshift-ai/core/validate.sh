#!/usr/bin/env bash
# Check OpenShift AI, its enabled components and its dashboard. Read-only.
# Usage: validate.sh [--readiness]   Both forms run the same checks. Normally called by the shared validate.sh.
# Exit codes: 0 passed, 1 failed, 2 pending.
set -euo pipefail
# shellcheck source=../../../../../deployment/scripts/components.sh
source "$(dirname "${BASH_SOURCE[0]}")/../../../../../deployment/scripts/components.sh"
guard
CORE=gitops/01-enterprise-ai-platform/infrastructure/openshift-ai/core

# The other findings depend on the settings in Git, so compare those first.
desired "$CORE" | compare >"$work/core" || stop PENDING "The OpenShift AI resources could not be read" "Resolve access, then rerun."
while IFS=$'\t' read -r kind changed; do
    if [[ $changed == absent ]]; then report PENDING "$kind does not exist" "Run deploy.sh --component platform-rhoai-core."
    elif [[ -n $changed ]]; then report FAIL "$kind differs from Git: $changed" "Find out what changed it. Argo CD restores it while automated sync works."
    else report PASS "$kind matches Git"; fi
done < <(jq -r '[.want.kind, (if .live == null then "absent" else . as $pair | [.want | paths(type != "object" and type != "array") | select(.[0] | IN("spec", "rules", "roleRef", "subjects")) | . as $path
    | select((try ($pair.live | getpath($path)) catch null) != ($pair.want | getpath($path))) | map(tostring) | join(".")] | join(", ") end)] | @tsv' "$work/core")

# A component that is off reports Removed. platform-observability checks the telemetry conditions of DSCInitialization.
for kind in DSCInitialization DataScienceCluster; do
    IFS=$'\t' read -r phase waiting < <(jq -r --arg kind "$kind" 'select(.want.kind == $kind) | .live | [(.status.phase // "not reported"),
        ([.status.conditions[]? | select(.status != "True" and .severity != "Info" and .reason != "Removed" and (.type | endswith("Ready"))) | .type] | join(", "))] | @tsv' "$work/core") || true
    if [[ ${phase:-} == Ready && -z $waiting ]]; then report PASS "$kind is Ready"; else
        report PENDING "$kind is ${phase:-absent}${waiting:+, waiting for $waiting}" "Inspect: oc describe $kind"
    fi
done
for api in llminferenceservices.serving.kserve.io mlflows.mlflow.opendatahub.io modelregistries.modelregistry.opendatahub.io evalhubs.trustyai.opendatahub.io odhdashboardconfigs.opendatahub.io; do
    established=$(read_resource CustomResourceDefinition.v1.apiextensions.k8s.io "$api" | jq -r '[.status.conditions[]? | select(.type == "Established")][0].status // "absent"') || established=unreadable
    if [[ $established == True ]]; then report PASS "The API $api is served"; else report PENDING "The API $api is not served ($established)" "Inspect: oc describe datasciencecluster default-dsc"; fi
done
# One Kueue instance serves OpenShift AI and everything else.
kueues=$(read_list Kueue.v1.kueue.openshift.io | jq '.items | length') || kueues=unreadable
case "$kueues" in
    1) report PASS "One Kueue instance exists" ;;
    0) report PENDING "Kueue has no instance yet" "OpenShift AI creates it. Inspect: oc describe datasciencecluster default-dsc" ;;
    *) report FAIL "Kueue instances: $kueues" "Expect exactly one. Inspect: oc get kueues.kueue.openshift.io" ;;
esac
workloads=$(read_list Deployment.v1.apps redhat-ods-applications) || workloads=""
if [[ -n $workloads ]]; then check_workloads "The OpenShift AI application namespace" '["rhods-dashboard"]' "$workloads" redhat-ods-applications; else
    report PENDING "The OpenShift AI workloads could not be read" "Resolve access, then rerun."
fi
finish

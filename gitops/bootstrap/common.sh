#!/usr/bin/env bash
# What only the bootstrap scripts share. Source it. It changes nothing by itself.

# shellcheck source=../../deployment/scripts/operations.sh
source "$(dirname "${BASH_SOURCE[0]}")/../../deployment/scripts/operations.sh"
bootstrap="$root/gitops/bootstrap"

MARKER=rhai-demo-bootstrap
PACKAGE=openshift-gitops-operator
OPERATOR_NS=openshift-gitops-operator
PLUGIN=gitops-plugin

instance_phase() { read_resource ArgoCD.v1beta1.argoproj.io "$INSTANCE_NS" "$INSTANCE_NS" | jq -r '.status.phase // "absent"'; }
instance_available() { [[ $(instance_phase) == Available ]]; }

#!/usr/bin/env bash
# What only the bootstrap commands share. Source it, then call begin. Sourcing changes nothing.

# shellcheck source=common.sh
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
bootstrap="$root/deployment/bootstrap"

MARKER=rhai-demo-bootstrap
PACKAGE=openshift-gitops-operator
OPERATOR_NS=openshift-gitops-operator
PLUGIN=gitops-plugin

instance_phase() { read_resource ArgoCD.v1beta1.argoproj.io "$INSTANCE_NS" "$INSTANCE_NS" | jq -r '.status.phase // "absent"'; }
instance_available() { [[ $(instance_phase) == Available ]]; }

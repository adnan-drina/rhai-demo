#!/usr/bin/env bash
# What only the bootstrap commands share. Source it, then call begin. Sourcing changes nothing.

# shellcheck source=common.sh
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
bootstrap="$root/deployment/bootstrap"

MARKER=rhai-demo-bootstrap
PACKAGE=openshift-gitops-operator
OPERATOR_NS=openshift-gitops-operator
PLUGIN=gitops-plugin

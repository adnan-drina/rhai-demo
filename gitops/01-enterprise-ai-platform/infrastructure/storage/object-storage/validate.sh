#!/usr/bin/env bash
# Check OpenShift Data Foundation and its object gateway. Read-only. tests/functional.sh proves that a bucket works.
# Usage: validate.sh [--readiness]   Both forms run the same checks. Normally called by the shared validate.sh.
# Exit codes: 0 passed, 1 failed, 2 pending.
set -euo pipefail
here=$(dirname "${BASH_SOURCE[0]}")
# shellcheck source=../../../../../deployment/scripts/components.sh
source "$here/../../../../../deployment/scripts/components.sh"
guard
NS=openshift-storage
check_operators gitops/01-enterprise-ai-platform/infrastructure/storage/object-storage \
    storageclusters.ocs.openshift.io noobaas.noobaa.io backingstores.noobaa.io objectbucketclaims.objectbucket.io
# check_phase <kind.version.group> <name> <subject>: the Operator reports the resource as Ready.
check_phase() {
    local phase
    phase=$(read_resource "$1" "$2" "$NS" | jq -r '.status.phase // "absent"') || phase=unreadable
    if [[ $phase == Ready ]]; then report PASS "$3 is Ready"; else
        report PENDING "$3 is not Ready ($phase)" "Allow about ten minutes after an installation or restart. Inspect: oc describe ${1%%.*} $2 -n $NS"
    fi
}
check_phase StorageCluster.v1.ocs.openshift.io ocs-storagecluster "The StorageCluster"
check_phase NooBaa.v1alpha1.noobaa.io noobaa "The object gateway"
check_phase BackingStore.v1alpha1.noobaa.io noobaa-default-backing-store "The default backing store"
class=$(read_resource StorageClass.v1.storage.k8s.io openshift-storage.noobaa.io | jq -r '.provisioner // "absent"') || class=unreadable
if [[ $class == openshift-storage.noobaa.io/obc ]]; then report PASS "Buckets can be claimed through openshift-storage.noobaa.io"; else
    report PENDING "The bucket StorageClass openshift-storage.noobaa.io is not available ($class)" "The Operator creates it once the gateway is ready."
fi
finish

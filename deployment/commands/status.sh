#!/usr/bin/env bash
# Show what is deployed. Read-only. It reports what Argo CD says and judges nothing. The command validate does that.
# Exit codes: 0 shown, 1 refused, 2 something could not be read.
set -euo pipefail
# shellcheck source=../lib/gitops.sh
source "$(dirname "${BASH_SOURCE[0]}")/../lib/gitops.sh"
begin
if (($#)); then bad_usage; fi

echo "Status · read-only"
guard
[[ $(read_resource CustomResourceDefinition.v1.apiextensions.k8s.io applicationsets.argoproj.io) != null ]] || stop INFO "OpenShift GitOps is not installed" "Start with: ./deployment/deploy.sh preflight"
sets=$(read_list ApplicationSet.v1alpha1.argoproj.io "$INSTANCE_NS") && apps=$(read_list Application.v1alpha1.argoproj.io "$INSTANCE_NS") ||
    stop PENDING "The Applications could not be read" "Resolve access, then rerun."
for stage in "$root"/gitops/platform/argocd/overlays/* "$root"/gitops/solutions/*/argocd/overlays/* "$root"/demos/*/gitops/argocd/overlays/*; do
    [[ -d $stage && ${stage%/*} != "${module:-}" ]] || continue
    module=${stage%/*} stage=${stage#"$root"/}
    name=$(set_name "$stage") present=$(deployed_stage "$stage") || stop PENDING "The stage could not be read" "Resolve access, then rerun."
    [[ -n $present ]] || { echo "$name · not deployed"; continue; }
    echo "$name · stage ${present##*/} · follows $(jq -r --arg name "$name" '.items[] | select(.metadata.name == $name) | .spec.template.spec.source.targetRevision' <<<"$sets")"
    while IFS=$'\t' read -r id state; do report INFO "$id: $state"; done < <(jq -r --arg name "$name" '.items[] | select(any(.metadata.ownerReferences[]?; .name == $name))
        | [.metadata.name, "\(.status.sync.status // "Unknown"), \(.status.health.status // "Unknown") at \(.status.sync.revision // "nothing" | .[:12])"] | @tsv' <<<"$apps")
done
echo "  This is what Argo CD reports. To check whether a target is ready, run: ./deployment/deploy.sh validate <target>"
finish

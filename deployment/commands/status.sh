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
phase=$(read_resource ArgoCD.v1beta1.argoproj.io "$INSTANCE_NS" "$INSTANCE_NS" | jq -r '.status.phase // "not installed"') || stop PENDING "OpenShift GitOps could not be read" "Resolve access, then rerun."
report INFO "OpenShift GitOps: $phase"
[[ $phase != "not installed" ]] || stop INFO "Nothing is deployed" "Start with: ./deployment/deploy.sh preflight"
deployed=$(deployed_stages) && apps=$(read_list Application.v1alpha1.argoproj.io "$INSTANCE_NS") || stop PENDING "The Applications could not be read" "Resolve access, then rerun."
for module in $(modules); do
    name=$(render "$root/$module/base" | jq -r .metadata.name)
    live=$(live_set "$name") || stop PENDING "The ApplicationSet $name could not be read" "Resolve access, then rerun."
    at=$(grep "^$module/" <<<"$deployed") || at="that Git does not have"
    if [[ $live == null ]]; then echo "$name · not deployed"
    else echo "$name · stage ${at##*/} · follows $(short "$(jq -r '.spec.template.spec.source.targetRevision // "nothing"' <<<"$live")")"; fi
    # The last stage names every component of the module. One that is registered directly appears too.
    stages=("$root/$module"/overlays/*/)
    last=${stages[${#stages[@]} - 1]%/}
    while read -r id; do
        app=$(jq -c --arg id "$id" '.items[] | select(.metadata.name == $id)' <<<"$apps")
        [[ -n $app ]] || continue
        read -r sync health revision errors < <(application_status <<<"$app")
        report INFO "$id: $sync, $health at ${revision:0:12}${errors:+, $errors}"
    done < <(generated "${last#"$root"/}" | jq -r .name)
done
echo "  This is what Argo CD reports. To check whether a target is ready, run: ./deployment/deploy.sh validate <target>"
finish

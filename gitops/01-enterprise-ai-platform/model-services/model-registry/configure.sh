#!/usr/bin/env bash
# Create the database credentials of demo-registry and register the approved models. Normally called by the shared deploy.sh.
# Usage: configure.sh [--plan]
# Side effects: creates one Secret if it does not exist. Adds missing models, versions and artifacts to demo-registry. Never changes or deletes an entry.
# It registers a model only if the Model Catalog offers exactly the artifact in Git. Exit codes: 0 done, 1 failed, 2 pending.
set -euo pipefail
# shellcheck source=../../../../deployment/scripts/components.sh
source "$(dirname "${BASH_SOURCE[0]}")/../../../../deployment/scripts/components.sh"
guard
# shellcheck source=../../../../deployment/scripts/registry.sh
source "$(dirname "${BASH_SOURCE[0]}")/../../../../deployment/scripts/registry.sh"
if [[ ${1:-} == --plan ]]; then
    ensure_database "$REGISTRIES" demo-registry-database registry --plan
    while IFS= read -r model; do report INFO "Would register $(jq -r '"\(.name), version \(.version)"' <<<"$model") if it is missing"; done < <(approved_models)
    finish
fi
ensure_database "$REGISTRIES" demo-registry-database registry
available() { read_resource "Deployment.v1.apps" "$1" "$REGISTRIES" | jq -e '(.status.availableReplicas // 0) > 0' >/dev/null; }
for name in demo-registry model-catalog; do
    wait_for available "$name" || stop PENDING "$name is not available yet" "Inspect: oc get pods -n $REGISTRIES"
done

# find_in_catalog <model>: store {source, name} of the catalog entry that offers exactly this artifact.
find_in_catalog() {
    local uri hits source name
    uri=$(jq -r .uri <<<"$1")
    hits=$(rest GET "/api/model_catalog/v1alpha1/models?pageSize=100&q=$(encode "$(jq -r .catalogSearch <<<"$1")")") || return 2
    while IFS=$'\t' read -r source name; do
        [[ -n $name ]] || continue
        if rest GET "/api/model_catalog/v1alpha1/sources/$(encode "$source")/models/$(encode "$name")/artifacts?pageSize=100" |
            jq -e --arg uri "$uri" 'any(.items[]?; .uri == $uri)' >/dev/null; then
            entry=$(jq -nc --arg source "$source" --arg name "$name" '{source: $source, name: $name}')
            return 0
        fi
    done < <(jq -r '.items[]? | [.source_id, .name] | @tsv' <<<"$hits")
    return 1
}
while IFS= read -r model <&3; do
    IFS=$'\t' read -r name version uri < <(jq -r '[.name, .version, .uri] | @tsv' <<<"$model")
    forward "$REGISTRIES" deployment/demo-registry 8080 || stop FAIL "demo-registry could not be reached" "Inspect: oc get pods -n $REGISTRIES"
    found=$(registered "$model") || stop FAIL "demo-registry did not answer" "Inspect: oc logs deployment/demo-registry -n $REGISTRIES"
    read -r model_id version_id known <<<"$found" || true
    if [[ -n ${known:-} ]]; then
        [[ $known == "$uri" ]] || stop FAIL "$name, version $version is registered with another artifact" "A version never changes. Give the new artifact a new version in registered-models.yaml."
        report PASS "$name, version $version is registered with the approved artifact"
        continue
    fi
    forward "$REGISTRIES" deployment/model-catalog 8080 || stop FAIL "The Model Catalog could not be reached" "Inspect: oc get pods -n $REGISTRIES"
    code=0
    find_in_catalog "$model" || code=$?
    ((code != 2)) || stop FAIL "The Model Catalog did not answer" "Inspect: oc logs deployment/model-catalog -n $REGISTRIES"
    ((code == 0)) || stop FAIL "The Model Catalog does not offer the approved artifact of $name" "Do not replace it. Compare the catalog with registered-models.yaml and ask the owner."
    report PASS "The Model Catalog offers the approved artifact of $name"
    guard
    forward "$REGISTRIES" deployment/demo-registry 8080 || stop FAIL "demo-registry could not be reached" "Rerun."
    if [[ -z ${model_id:-} ]]; then
        model_id=$(rest POST "$API/registered_models" "$(jq -c --argjson entry "$entry" '{name, description, license, provider: "Red Hat AI", state: "LIVE"}
            | . + {customProperties: {catalog_source: {metadataType: "MetadataStringValue", string_value: $entry.source}, catalog_model: {metadataType: "MetadataStringValue", string_value: $entry.name}}}' <<<"$model")" |
            jq -re .id) || stop FAIL "$name could not be registered" "Rerun. Existing entries are reused."
    fi
    if [[ -z ${version_id:-} ]]; then
        version_id=$(rest POST "$API/model_versions" "$(jq -c --arg id "$model_id" '{name: .version, description, registeredModelId: $id, state: "LIVE"}' <<<"$model")" |
            jq -re .id) || stop FAIL "Version $version of $name could not be registered" "Rerun. Existing entries are reused."
    fi
    rest POST "$API/model_versions/$version_id/artifacts" "$(jq -c --argjson entry "$entry" '{artifactType: "model-artifact", name: "\(.name)-\(.version)", uri, modelFormatName: .format,
        state: "LIVE", modelSourceKind: "catalog", modelSourceGroup: $entry.source, modelSourceName: $entry.name}' <<<"$model")" |
        jq -re .id >/dev/null || stop FAIL "The artifact of $name could not be registered" "Rerun. Existing entries are reused."
    report PASS "Registered $name, version $version"
done 3< <(approved_models)
finish

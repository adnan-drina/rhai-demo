#!/usr/bin/env bash
# Functions for demo-registry, shared by the registry and the models. Source it after components.sh. It changes nothing by itself.

REGISTRIES=rhoai-model-registries
# approved_models: the models in Git, one JSON object per line.
approved_models() {
    desired gitops/01-enterprise-ai-platform/model-services/model-registry |
        jq -c 'select(.kind == "ConfigMap" and .metadata.name == "demo-registry-models") | .data["models.json"] | fromjson[]'
}
# rest <method> <path> [<JSON>]: call the API that forward opened. The API listens inside the pod, behind the access check of the registry,
# so this path needs permission to open ports in the project. Prints the answer.
rest() {
    local args=(--silent --fail --max-time 30 --request "$1" --header "Content-Type: application/json")
    [[ -z ${3:-} ]] || args+=(--data "$3")
    curl "${args[@]}" "http://127.0.0.1:$local_port$2" 2>"$work/error"
}
API=/api/model_registry/v1alpha3
encode() { jq -rn --arg value "$1" '$value | @uri'; }
# registered <approved model>: "<model ID> <version ID> <artifact URI>" as registered, or nothing if a part is missing. Fails if the API does.
registered() {
    local name version models versions artifacts model_id version_id
    IFS=$'\t' read -r name version < <(jq -r '[.name, .version] | @tsv' <<<"$1")
    models=$(rest GET "$API/registered_models?pageSize=1000") || return 1
    model_id=$(jq -r --arg name "$name" '[.items[]? | select(.name == $name)][0].id // ""' <<<"$models")
    [[ -n $model_id ]] || return 0
    versions=$(rest GET "$API/registered_models/$model_id/versions?pageSize=1000") || return 1
    version_id=$(jq -r --arg name "$version" '[.items[]? | select(.name == $name)][0].id // ""' <<<"$versions")
    [[ -n $version_id ]] || { echo "$model_id"; return 0; }
    artifacts=$(rest GET "$API/model_versions/$version_id/artifacts?pageSize=1000") || return 1
    jq -r --arg ids "$model_id $version_id" '$ids + " " + ([.items[]? | select(.artifactType == "model-artifact")][0].uri // "")' <<<"$artifacts"
}
# registered_as <artifact URI>: "<model ID> <version ID>" of the approved model with exactly this artifact, or nothing. Fails if the API does.
registered_as() {
    local model found model_id version_id known
    while IFS= read -r model; do
        [[ $(jq -r .uri <<<"$model") == "$1" ]] || continue
        found=$(registered "$model") || return 1
        read -r model_id version_id known <<<"$found" || true
        if [[ -n $known && $known == "$1" ]]; then echo "$model_id $version_id"; return 0; fi
    done < <(approved_models)
}
# link_of: "<registry> <model ID> <version ID>" from the labels of the deployment on standard input, or nothing if one is missing.
LINK=modelregistry.opendatahub.io
link_of() {
    jq -r --arg l "$LINK" '.metadata.labels // {} | [.[$l + "/name"], .[$l + "/registered-model-id"], .[$l + "/model-version-id"]] | if all(. != null) then join(" ") else "" end'
}

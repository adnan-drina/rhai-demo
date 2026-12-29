#!/usr/bin/env bash
# The model registry and the models that are linked to it.
# Source it. A step carries the ID of its component, and commands/step.sh runs it. The README of the component says why it is needed.

REGISTRIES=rhoai-model-registries
# approved_models: the models in Git, one JSON object per line. The stage prepare-candidate adds the candidates.
approved_models() {
    desired platform-model-registry |
        jq -c 'select(.kind == "ConfigMap" and .metadata.name == "demo-registry-models") | .data | (.["models.json"], .["candidates.json"] // empty) | fromjson[]'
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

# Create the database credentials of demo-registry and register the approved models.
# Side effects: creates one Secret if it does not exist. Adds missing models, versions and artifacts to demo-registry. Never changes or deletes an entry.
# It registers a model only if the Model Catalog offers exactly the artifact in Git. The catalog names images by tag, so the registry says which digest is behind it.
configure_platform_model_registry() {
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

    # digest_of <image>: the digest behind a tag. The cluster looks it up with its own access to the registry. Nothing is stored, because import is false.
    digest_of() {
        jq -nc --arg image "$1" --arg namespace "$REGISTRIES" '{apiVersion: "image.openshift.io/v1", kind: "ImageStreamImport", metadata: {name: "lookup", namespace: $namespace},
            spec: {import: false, images: [{from: {kind: "DockerImage", name: $image}, importPolicy: {importMode: "PreserveOriginal"}}]}}' |
            oc --request-timeout=30s create -f - -o json 2>"$work/error" | jq -re '.status.images[0].image.metadata.name'
    }
    # find_in_catalog <model>: store {source, name} of the catalog entry that offers exactly this artifact. Otherwise store the build that it offers instead.
    find_in_catalog() {
        local uri hits source name offer digest
        uri=$(jq -r .uri <<<"$1")
        other=""
        hits=$(rest GET "/api/model_catalog/v1alpha1/models?pageSize=100&q=$(encode "$(jq -r .catalogSearch <<<"$1")")") || return 2
        while IFS=$'\t' read -r source name; do
            [[ -n $name ]] || continue
            # Without the type, hundreds of benchmark results fill the page.
            offer=$(rest GET "/api/model_catalog/v1alpha1/sources/$(encode "$source")/models/$(encode "$name")/artifacts?artifactType=model-artifact&pageSize=100" |
                jq -r --arg image "${uri%@*}" '[.items[]?.uri // empty | select(sub("[@:][^/]*$"; "") == $image)][0] // ""') || return 2
            [[ -n $offer ]] || continue
            if [[ $offer == *@* ]]; then digest=${offer#*@}; else guard; digest=$(digest_of "${offer#oci://}") || return 3; fi
            if [[ $digest == "${uri#*@}" ]]; then
                entry=$(jq -nc --arg source "$source" --arg name "$name" '{source: $source, name: $name}')
                return 0
            fi
            other="${offer##*/} is $digest"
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
        ((code != 3)) || stop FAIL "The registry did not say which build of $name the Model Catalog offers" "Check that the cluster can pull from registry.redhat.io, then rerun."
        [[ -z $other ]] || ((code == 0)) || stop FAIL "The Model Catalog offers another build of $name: $other" "Do not replace it. Ask the owner which build is approved."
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
}

# demo-registry holds each approved model with its artifact, and the Model Catalog runs. No status in the cluster reports either.
validate_platform_model_registry() {
    check_ready "The Model Catalog" Deployment.v1.apps model-catalog "$REGISTRIES" Available
    if forward "$REGISTRIES" deployment/demo-registry 8080; then
        while IFS= read -r model <&3; do
            IFS=$'\t' read -r name version uri < <(jq -r '[.name, .version, .uri] | @tsv' <<<"$model")
            known=""
            found=$(registered "$model") && read -r _ _ known <<<"$found" || true
            if [[ $known == "$uri" ]]; then report PASS "$name, version $version is registered with the approved artifact"
            elif [[ -n $known ]]; then report FAIL "$name, version $version is registered with another artifact" "Compare it with registered-models.yaml before anyone deploys it."
            else report PENDING "$name, version $version is not registered completely" "Deploy its stage again."; fi
        done 3< <(approved_models)
    else
        report PENDING "demo-registry could not be reached" "Inspect: oc get pods -n $REGISTRIES"
    fi
    finish
}

# Before the first model, the inference gateway enforces its authentication over TLS. A stage deployed alone does not check the earlier ones again.
# A model that exists already is judged by the validation, because its route can be gone while the GPU is paused.
preflight_platform_model_qwen3_8_27b() {
    if [[ ${1:-} == --plan ]]; then report INFO "Before the first model, the inference gateway must enforce its authentication over TLS"; finish; fi
    live=$(read_resource LLMInferenceService.v1alpha2.serving.kserve.io qwen3-8-27b private-models) || stop PENDING "The model could not be read" "Resolve access, then rerun."
    if [[ $live != null ]]; then report INFO "The model exists already, so this is not its first deployment"; finish; fi
    count_step validate platform-maas-operators
    count_step validate platform-inference-services
    finish
}

# Link a deployed model to its entry in demo-registry and let it follow its GPU.
# Side effects: sets three labels on the model. The dashboard uses them to show the deployment with its registered version.
#   They are not in Git, because the registry assigns the numbers. Stops the model if GPU capacity is paused, as gpu pause does, and starts it again
#   with apply --gpu. Only gpu resume --candidate starts a candidate. The first model also removes the temporary route of the inference gateway, which its
#   preflight has used. Changes nothing if all of this is right.
configure_platform_model_qwen3_8_27b() {
    [[ ${1:-} != --plan ]] || link_model qwen3-8-27b main --plan
    guard
    oc --request-timeout=15s delete httproutes.gateway.networking.k8s.io "$CHECK_ROUTE" -n private-models --ignore-not-found >/dev/null 2>"$work/error" ||
        stop FAIL "The temporary route $CHECK_ROUTE could not be removed" "Check permissions, then rerun."
    link_model qwen3-8-27b main
}
configure_platform_model_qwen3_8_27b_fp8() { link_model qwen3-8-27b-fp8 candidate "${1:-}"; }
link_model() { # link_model <model> <main|candidate> [--plan]
    local change="" NAME=$1
    if [[ ${3:-} == --plan ]]; then report INFO "Would label $NAME with its numbers in demo-registry, and keep it stopped while its GPU is paused"; finish; fi
    live=$(read_resource LLMInferenceService.v1alpha2.serving.kserve.io "$NAME" private-models) && [[ $live != null ]] || stop FAIL "The model could not be read" "Resolve access, then rerun."
    stopped=$(jq -r --arg stop "$STOP" '.metadata.annotations[$stop] // "false"' <<<"$live")
    if gpu_paused "$2"; then [[ $stopped == true ]] || change="$STOP=true"
    elif [[ $2 == main && $stopped == true && -n ${GPU_ZONE:-} ]]; then change="$STOP-"; fi
    if [[ -n $change ]]; then
        guard
        oc --request-timeout=15s annotate llminferenceservices.serving.kserve.io "$NAME" -n private-models "$change" --overwrite >/dev/null 2>"$work/error" ||
            stop FAIL "The model $NAME could not be changed" "Check permissions, then rerun."
        report INFO "$(if [[ $change == *- ]]; then echo "$NAME starts, because a GPU is running"; else echo "$NAME stays stopped, because its GPU is paused"; fi)"
    fi
    forward "$REGISTRIES" deployment/demo-registry 8080 || stop FAIL "demo-registry could not be reached" "Run: ./deployment/deploy.sh validate --component platform-model-registry"
    entry=$(registered_as "$(jq -r .spec.model.uri <<<"$live")") || stop FAIL "demo-registry did not answer" "Run: ./deployment/deploy.sh validate --component platform-model-registry"
    [[ -n $entry ]] || stop FAIL "The deployed artifact is not registered in demo-registry" "Register it first. Do not deploy another artifact."
    if [[ $(link_of <<<"$live") != "demo-registry $entry" ]]; then
        read -r model_id version_id <<<"$entry"
        label=$LINK
        guard
        oc --request-timeout=15s label llminferenceservices.serving.kserve.io "$NAME" -n private-models --overwrite "$label/registered-model-id=$model_id" \
            "$label/model-version-id=$version_id" "$label/name=demo-registry" >/dev/null 2>"$work/error" || stop FAIL "The model could not be labelled" "Check permissions, then rerun."
    fi
    report PASS "$NAME is linked to its version in demo-registry"
    finish
}

# The model’s registry link, its pod and its admission by Kueue. Its status reports none of these. Who may call it is shown by the functional tests. Sends no request.
validate_platform_model_qwen3_8_27b() { check_model qwen3-8-27b nvidia-rtxpro6000 gpu; }
validate_platform_model_qwen3_8_27b_fp8() { check_model qwen3-8-27b-fp8 nvidia-rtxpro6000-candidate "$CANDIDATE_QUEUE"; }
check_model() { # check_model <model> <accelerator of its worker> <its queue>
    NAME=$1 NS=private-models
    live=$(read_resource LLMInferenceService.v1alpha2.serving.kserve.io "$NAME" "$NS") || stop PENDING "The model could not be read" "Resolve access, then rerun."
    [[ $live != null ]] || stop PENDING "The model does not exist" "Deploy its stage again."
    uri=$(jq -r .spec.model.uri <<<"$live")
    linked=$(link_of <<<"$live")
    if [[ -z $linked ]]; then report PENDING "The model is not linked to demo-registry" "Deploy its stage again."
    elif ! forward "$REGISTRIES" deployment/demo-registry 8080 || ! entry=$(registered_as "$uri"); then
        report PENDING "The registry link could not be compared with demo-registry" "Run: ./deployment/deploy.sh validate --component platform-model-registry"
    elif [[ $linked == "demo-registry $entry" ]]; then report PASS "The model is linked to its version in demo-registry"
    else report FAIL "The model is linked to another entry than its artifact has in demo-registry" "Find out what changed. Then deploy its stage again."; fi
    # The status of the model says Ready while its only pod still loads, because the Deployment may have one unavailable pod. So look at the pod too.
    # A model that waits for a GPU has no workload yet. The shared validation reports that.
    [[ $(jq -r '[.status.conditions[]? | select(.type == "Ready") | .status][0]' <<<"$live") == True ]] || finish
    # Kueue adds the selector of the approved hardware when it admits the pod, so a pod that runs with it is on such a worker.
    running=$(read_list Pod "$NS" | jq --arg name "$NAME" --arg accelerator "$2" 'any(.items[]; .metadata.labels["app.kubernetes.io/name"] == $name
        and .spec.nodeSelector["cluster-api/accelerator"] == $accelerator and any(.spec.containers[]; .resources.requests["nvidia.com/gpu"] != null) and any(.status.conditions[]?; .type == "Ready" and .status == "True"))') || running=unreadable
    if [[ $running == true ]]; then report PASS "The pod of the model is Ready on the approved GPU worker"; else report PENDING "No pod of the model is Ready on the approved GPU worker ($running)" "Inspect: oc get pods -n $NS"; fi
    # The queue belongs to this project, and the model is all that asks for a GPU in it. Kueue itself counts what it admitted.
    admitted=$(read_resource LocalQueue.v1beta2.kueue.x-k8s.io "$3" "$NS" | jq '.status.admittedWorkloads // 0') || admitted=0
    if ((admitted)); then report PASS "Kueue admitted the model through the queue $3"; else report PENDING "Kueue has admitted nothing through the queue $3" "Inspect: oc describe localqueue $3 -n $NS"; fi
    finish
}

# OpenShift AI puts both policies on the gateway: one authenticates every caller, and one refuses every model without a limit.
GATEWAY_POLICIES='["AuthPolicy openshift-ingress/'$MAAS_GATEWAY'", "TokenRateLimitPolicy openshift-ingress/'$MAAS_GATEWAY'"]'
# unenforced <JSON list of "kind namespace/target">: which of these policies Connectivity Link does not report as enforced.
unenforced() {
    read_list AuthPolicy.v1.kuadrant.io,TokenRateLimitPolicy.v1alpha1.kuadrant.io | jq -r --argjson wanted "$1" '
        $wanted - [.items[] | select(any(.status.conditions[]?; .type == "Enforced" and .status == "True")) | "\(.kind) \(.metadata.namespace)/\(.spec.targetRef.name)"] | join(", ")'
}
# Before Qwen moves, its new gateway already enforces them. Every deployment of the stage runs this before it writes anything.
preflight_platform_model_publication() {
    if [[ ${1:-} == --plan ]]; then report INFO "Before the model moves, the MaaS gateway must enforce authentication and token limits"; finish; fi
    missing=$(unenforced "$GATEWAY_POLICIES") || stop PENDING "The policies of the gateway could not be read" "Resolve access, then rerun."
    [[ -z $missing ]] || stop PENDING "Not enforced: $missing" "Finish stage 08 first. Inspect: oc get authpolicy,tokenratelimitpolicy -n openshift-ingress"
    report PASS "The gateway enforces authentication and refuses models without a limit"
    finish
}
# Who may call the published models, and that the gateway enforces it. An administrator can also add a policy or a subscription in the dashboard.
# Argo CD does not know about those, so anything outside Git is a finding here.
validate_platform_model_publication() {
    read_list MaaSAuthPolicy.v1alpha1.maas.opendatahub.io,MaaSSubscription.v1alpha1.maas.opendatahub.io >"$work/access" ||
        stop PENDING "The policies of Models-as-a-Service could not be read" "Resolve access, then rerun."
    # A candidate brings its own policies for evaluators, as the external models do.
    components "$STAGE" | jq -r '.name | select(startswith("platform-model-") or . == "platform-external-models")' | while read -r id; do desired "$id"; done >"$work/published"
    others=$(jq -rs --slurpfile live "$work/access" 'def name: "\(.kind) \(.metadata.namespace)/\(.metadata.name)";
        [$live[0].items[] | name] - map(name) | join(", ")' "$work/published") || stop PENDING "The policies could not be compared with Git" "Rerun."
    if [[ -z $others ]]; then report PASS "Only the policies and subscriptions in Git give access to a model"; else
        report FAIL "These give access and are not in Git: $others" "Ask who added them. Publication needs the approval of the owner."; fi
    # Besides the two policies of the gateway, each model has its own limits, on its route. OpenShift AI removes the route of a stopped model, so nobody can
    # reach it and it has no limits either. With --deployed only that is accepted, and for a candidate always. A route without limits never is.
    routes="[]"
    stopped=$(stopped_models "$([[ ${1:-} == --deployed ]] || echo candidate)") || stopped="[]"
    if [[ $stopped != "[]" ]]; then
        routes=$(read_list HTTPRoute.v1.gateway.networking.k8s.io | jq -c '[.items[] | "\(.metadata.namespace)/\(.metadata.name)"]') || stop PENDING "The routes of the models could not be read" "Resolve access, then rerun."
        report INFO "Stopped with their GPU: $(jq -r 'join(", ")' <<<"$stopped"). A stopped model has no route, so its limits are checked once it runs"
    fi
    missing=$(jq -cs --argjson gateway "$GATEWAY_POLICIES" --argjson stopped "$stopped" --argjson routes "$routes" '
        $gateway + (map(select(.kind == "MaaSModelRef" and .spec.modelRef.kind == "LLMInferenceService") | "\(.metadata.namespace)/\(.spec.modelRef.name)" | select((IN($stopped[]) | not) or ("\(.)-kserve-route" | IN($routes[])))
            | "TokenRateLimitPolicy \(.)-kserve-route"))' "$work/published") &&
        missing=$(unenforced "$missing") || missing=unreadable
    if [[ -z $missing ]]; then report PASS "The policies for authentication and token limits are enforced for each published model that has a route. This does not show that every token is counted"; else
        report PENDING "Not enforced: $missing" "Allow a minute after a deployment. Inspect: oc get authpolicy,tokenratelimitpolicy -A"; fi
    finish
}

# ---- External models ----
# providers: "<provider> <its Secret> <its setting in .env>", such as "openai openai-api-key OPENAI_API_KEY".
providers() { desired platform-external-models | jq -r 'select(.kind == "ExternalProvider") | "\(.metadata.name) \(.spec.auth.secretRef.name) \(.metadata.name | ascii_upcase)_API_KEY"'; }
provider_key() { read_resource Secret "$1" external-models | jq -r 'if . == null then "absent" elif (.data["api-key"] // "") == "" then "empty" else "present" end'; }
# Give OpenShift AI the key of each provider.
# Reads a key from .env, and only if its Secret does not exist yet. Side effects: creates that Secret. It is not a manifest, because Git holds no credentials.
configure_platform_external_models() {
    while read -r provider secret setting; do
        if [[ ${1:-} == --plan ]]; then report INFO "Would create the Secret $secret from $setting in .env if it does not exist"; continue; fi
        state=$(provider_key "$secret") || stop FAIL "The key for $provider could not be checked" "Resolve access, then rerun."
        if [[ $state != absent ]]; then report INFO "The Secret $secret exists and stays unchanged"; continue; fi
        key=$(read_setting "$setting")
        [[ -n $key ]] || { report PENDING "OpenShift AI has no key for $provider, and .env has no $setting" "Set it as described in env.example, then rerun."; continue; }
        guard
        # The key goes through a pipe, because arguments are visible to other processes.
        printf '%s' "$key" | jq -Rsc --arg name "$secret" '{apiVersion: "v1", kind: "Secret", type: "Opaque", data: {"api-key": @base64},
                metadata: {name: $name, namespace: "external-models", labels: {"inference.llm-d.ai/ipp-managed": "true", "app.kubernetes.io/managed-by": "rhai-demo"}}}' |
            oc --request-timeout=15s create -f - >/dev/null 2>"$work/error" || stop FAIL "The Secret $secret could not be created" "Check permissions, then rerun."
        report PASS "Created the Secret $secret"
    done < <(providers)
    finish
}

# The keys, and the limits of each external model. OpenShift AI creates the route of a model and generates its name.
validate_platform_external_models() {
    while read -r provider secret setting; do
        state=$(provider_key "$secret") || state=unreadable
        if [[ $state == present ]]; then report PASS "OpenShift AI has a key for $provider"; else
            report PENDING "The key for $provider is $state" "Set $setting in .env, then deploy the stage again."; fi
    done < <(providers)
    read_list HTTPRoute.v1.gateway.networking.k8s.io external-models >"$work/routes" &&
        missing=$(desired platform-external-models | jq -cs --argjson gateway "$GATEWAY_POLICIES" --slurpfile routes "$work/routes" '
        $gateway + map(select(.kind == "ExternalModel") | .metadata as $m
            | first($routes[0].items[] | select(any(.metadata.ownerReferences[]?; .kind == "ExternalModel" and .name == $m.name)) | .metadata.name) // "no route of \($m.name)"
            | "TokenRateLimitPolicy \($m.namespace)/\(.)")') &&
        missing=$(unenforced "$missing") || missing=unreadable
    if [[ -z $missing ]]; then report PASS "The policies for authentication and token limits are enforced for each external model. This does not show that every token is counted"; else
        report PENDING "Not enforced: $missing" "Allow a minute after a deployment. Inspect: oc get authpolicy,tokenratelimitpolicy -A"; fi
    finish
}

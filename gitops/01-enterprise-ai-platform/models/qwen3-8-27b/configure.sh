#!/usr/bin/env bash
# Link the deployed model to its entry in demo-registry. Normally called by the shared deploy.sh.
# Usage: configure.sh [--plan]
# Side effects: sets three labels on the model. The dashboard uses them to show the deployment with its registered version.
# They are not in Git, because the registry assigns the numbers. Changes nothing if they are right. Exit codes: 0 done, 1 failed.
set -euo pipefail
# shellcheck source=../../../../deployment/scripts/components.sh
source "$(dirname "${BASH_SOURCE[0]}")/../../../../deployment/scripts/components.sh"
guard
# shellcheck source=../../../../deployment/scripts/registry.sh
source "$(dirname "${BASH_SOURCE[0]}")/../../../../deployment/scripts/registry.sh"
NAME=qwen3-8-27b
if [[ ${1:-} == --plan ]]; then report INFO "Would label $NAME with its numbers in demo-registry"; finish; fi
live=$(read_resource LLMInferenceService.v1alpha2.serving.kserve.io "$NAME" private-models) || stop FAIL "The model could not be read" "Resolve access, then rerun."
forward "$REGISTRIES" deployment/demo-registry 8080 || stop FAIL "demo-registry could not be reached" "Run validate.sh --component platform-model-registry."
entry=$(registered_as "$(jq -r .spec.model.uri <<<"$live")") || stop FAIL "demo-registry did not answer" "Run validate.sh --component platform-model-registry."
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

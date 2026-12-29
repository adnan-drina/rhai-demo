#!/usr/bin/env bash
# Measure the restricted model with the benchmarks in Git. EvalHub runs them and records the results in MLflow. Nothing here promotes a model.
# Arguments: [--model <model in private-models>] [<benchmark>...], by default qwen3-8-27b with latency, concurrency, throughput and coding, one after the other.
# Side effects: one API key of the model’s subscription for evaluators for at most 4 hours, the Secret model-access in model-evaluation, evaluation jobs and
# their records. The key and the Secret are removed at the end, also after a failure or an interruption. Needs a running GPU.
# Exit codes: 0 every run completed, 1 failed, 2 the model is not ready or another qualification is running.
set -euo pipefail
# shellcheck source=../lib/gitops.sh
source "$(dirname "${BASH_SOURCE[0]}")/../lib/gitops.sh"
ACCOUNT=model-evaluator PROJECT=model-evaluation SECRET=model-access MODEL=qwen3-8-27b
KEY_ID=rhai-demo/api-key-id # The annotation that lets a later run revoke what an interrupted one left behind.
# Long answers need the address inside the cluster: the load balancer of AWS cuts a public connection that is silent for 5 minutes.
GATEWAY=https://maas-default-gateway-openshift-default.openshift-ingress.svc
definitions=gitops/platform/components/evalhub/benchmarks
if [[ ${1:-} == --model ]]; then
    MODEL=${2:-}
    [[ $MODEL =~ ^[a-z0-9-]+$ ]] || bad_usage
    shift 2
fi
runs=("$@")
((${#runs[@]})) || runs=(latency concurrency throughput coding)
key_id="" job=""

# evalhub <path> [<curl option>...]: one call with a fresh token. Opens the port again if it was lost.
evalhub() {
    local path=$1
    shift
    (account_token "$ACCOUNT" "$PROJECT") >/dev/null || return 1
    [[ -n $forward_pid ]] && kill -0 "$forward_pid" 2>/dev/null || forward evalhub service/evalhub 8443 || return 1
    call_service evalhub evalhub "/api/v1/evaluations/$path" "$work/$ACCOUNT" --header "X-Tenant: $PROJECT" "$@" >"$work/code" || { unforward; return 1; }
    [[ $(<"$work/code") == 2* ]]
}
# ours: the ID of the key in our Secret, "none" without a Secret. Fails for a Secret of someone else.
ours() {
    read_resource Secret "$SECRET" "$PROJECT" | jq -er --arg label "$MARKER" --arg id "$KEY_ID" 'if . == null then "none"
        elif .metadata.labels["app.kubernetes.io/managed-by"] == $label then .metadata.annotations[$id] // "unknown" else empty end'
}
drop_secret() {
    local found
    found=$(ours) || return 1
    [[ $found != none ]] || return 0
    oc --request-timeout=15s delete secret "$SECRET" -n "$PROJECT" >/dev/null 2>"$work/error"
}
# Every exit comes through here. Each part runs on its own, so one that fails does not keep the others from running.
remove_credentials() {
    local status=$? removed=true
    set +e
    trap '' INT TERM HUP
    if [[ -n $job ]]; then evalhub "jobs/$job" --request DELETE && report INFO "Cancelled the running evaluation"; fi
    if [[ -n $key_id ]]; then
        (guard; drop_secret) || { report FAIL "The Secret $SECRET could not be removed" "Run: oc delete secret $SECRET -n $PROJECT"; removed=false; }
        (account_token "$ACCOUNT" "$PROJECT"; revoke_key "$key_id" "$ACCOUNT") || removed=false
        if $removed; then report PASS "The key is revoked and its Secret removed"; else status=1; fi
    fi
    (exit "$status")
    cleanup
}

begin
trap remove_credentials EXIT
trap 'exit 1' HUP
guard
for run in "${runs[@]}"; do [[ -f $root/$definitions/$run.json ]] || stop FAIL "Git has no benchmark $run" "See $definitions/"; done
# What Argo CD deploys is what gets measured. A setting or a benchmark that only this checkout has must not look measured.
follow
check_published FAIL
((failed == 0)) || stop FAIL "This checkout differs from what the cluster runs, so nothing was measured" "Resolve the finding above, then rerun."
# candidate: what is measured. The generation changes with every setting of the model, so equal lines before and after a run mean the same configuration.
candidate() {
    read_resource LLMInferenceService.v1alpha2.serving.kserve.io "$MODEL" private-models |
        jq -re '[(.spec.model.uri | capture("@(?<digest>sha256:[0-9a-f]{64})$").digest), .metadata.uid, .metadata.generation, .metadata.annotations["serving.kserve.io/stop"] // "runs"] | join(" ")'
}
echo "Candidate"
# Synced, Healthy and Ready at the published commit. Argo CD compares every setting with Git, so nothing else has to.
code=0
"$BASH" "$root/deployment/commands/validate.sh" validate --component "platform-model-$MODEL" --component platform-model-publication || code=$?
((code == 0)) || stop "$(if ((code == 2)); then echo PENDING; else echo FAIL; fi)" "The model is not ready at the published revision, so nothing was measured" "Resolve the findings above, then rerun."
measured=$(candidate) || stop FAIL "The model could not be read" "Inspect: oc get llminferenceservice $MODEL -n private-models"
digest=${measured%% *}
serving=$(read_resource Application.v1alpha1.argoproj.io "platform-model-$MODEL" "$INSTANCE_NS" | jq -re .status.sync.revision) || stop FAIL "The deployed revision of the model could not be read" "Run: ./deployment/deploy.sh status"
open_maas

echo "Credentials"
evalhub "jobs?limit=100" || stop FAIL "EvalHub does not answer the account $ACCOUNT" "Run: ./deployment/deploy.sh validate --component platform-evaluation"
jq -e 'all(.items[]?; .status.state | IN("pending", "running") | not)' "$work/answer" >/dev/null || stop PENDING "An evaluation is still running" "Wait until it ends, then rerun."
left=$(ours) || stop FAIL "The Secret $SECRET in $PROJECT was not created by this command" "Its owner has to remove it first. Nothing was changed."
if [[ $left != none ]]; then
    (revoke_key "$left" "$ACCOUNT") >/dev/null || true # It may have ended by itself.
    drop_secret || stop FAIL "The Secret of an interrupted run could not be removed" "Check permissions, then rerun."
    report INFO "Removed what an interrupted run left behind"
fi
# Whoever publishes a model says which budget its evaluators have.
SUBSCRIPTION=$(read_list MaaSSubscription.v1alpha1.maas.opendatahub.io | jq -re --arg model "$MODEL" --arg account "system:serviceaccount:$PROJECT:$ACCOUNT" '[.items[]
    | select(any(.spec.owner.users[]?; . == $account) and any(.spec.modelRefs[]?; .namespace == "private-models" and .name == $model)) | .metadata.name] | if length == 1 then .[0] else empty end') ||
    stop FAIL "The account $ACCOUNT does not have exactly one subscription for $MODEL" "Compare the subscriptions with Git."
code=$(request_key "$SUBSCRIPTION" "$ACCOUNT" qualification 4h false) || code=none
[[ $code == 201 ]] && key_id=$(jq -re .id "$work/answer") || stop FAIL "The account $ACCOUNT got no API key (status $code)" "Inspect: oc get maassubscriptions,maasauthpolicies -n $MAAS_NS"
[[ $(jq -r .subscription "$work/answer") == "$SUBSCRIPTION" ]] || stop FAIL "The key belongs to another subscription" "Compare the subscriptions with Git."
jq -re '"Authorization: Bearer \(.key | strings)"' "$work/answer" >"$work/key"
ca=$(read_resource ConfigMap openshift-service-ca.crt "$PROJECT" | jq -re '.data["service-ca.crt"]') || stop FAIL "The CA of OpenShift services could not be read" "Check permissions, then rerun."
guard
# Through a pipe, because arguments are visible to other processes.
jq -c --arg ca "$ca" --arg name "$SECRET" --arg project "$PROJECT" --arg label "$MARKER" --arg id "$KEY_ID" '{apiVersion: "v1", kind: "Secret", type: "Opaque",
    metadata: {name: $name, namespace: $project, labels: {"app.kubernetes.io/managed-by": $label}, annotations: {($id): .id}}, data: {"api-key": (.key | @base64), ca_cert: ($ca | @base64)}}' "$work/answer" |
    oc --request-timeout=15s create -f - >/dev/null 2>"$work/error" || stop FAIL "The Secret $SECRET could not be created" "Check permissions, then rerun."
rm -f "$work/answer"
report PASS "The account $ACCOUNT has a key of the subscription $SUBSCRIPTION for at most 4 hours"

published_name=$(read_resource MaaSModelRef.v1alpha1.maas.opendatahub.io "$MODEL" private-models | jq -re .status.resolvedModelAlias) || stop FAIL "The model is not published" "Run: ./deployment/deploy.sh validate --component platform-model-publication"
code=$(call_maas /v1/models "$work/key") || code=none
[[ $code == 200 ]] && jq -e --arg name "$published_name" '[.data[]?.id] | index($name)' "$work/answer" >/dev/null || stop FAIL "The evaluator does not find $published_name (status $code)" "Run: ./deployment/deploy.sh test --component platform-model-publication"
jq -nc --arg model "$published_name" '{model: $model, max_tokens: 16, messages: [{role: "user", content: "ready"}]}' >"$work/request"
code=$(CALL_SECONDS=120 call_maas /v1/chat/completions "$work/key" --request POST --header "Content-Type: application/json" --data "@$work/request") || code=none
[[ $code == 200 ]] && jq -e '.usage.total_tokens > 0' "$work/answer" >/dev/null || stop FAIL "The evaluator got $code instead of an answer" "Run: ./deployment/deploy.sh test --component platform-model-publication"
report PASS "The evaluator finds $published_name and gets an answer through Models-as-a-Service"

benchmarks=$(git -C "$root" log -1 --format=%H -- "$definitions")
report INFO "Model $digest, serving revision ${serving:0:12}, benchmark revision ${benchmarks:0:12}"

for run in "${runs[@]}"; do
    echo "Benchmark · $run"
    jq --arg name "$published_name" --arg experiment "$MODEL-qualification" --arg url "https://$maas" --arg gateway "$GATEWAY" --arg digest "$digest" --arg serving "$serving" --arg benchmarks "$benchmarks" \
        'walk(if type == "string" then {MODEL_NAME: $name, EXPERIMENT: $experiment, MODEL_URL: $url, GATEWAY_URL: $gateway, MODEL_DIGEST: $digest, SERVING_COMMIT: $serving, BENCHMARK_COMMIT: $benchmarks}[.] // . else . end)' "$root/$definitions/$run.json" >"$work/request"
    evalhub jobs --request POST --header "Content-Type: application/json" --data "@$work/request" && job=$(jq -re .resource.id "$work/answer") ||
        { report FAIL "EvalHub did not accept the run (status $(cat "$work/code"))" "Inspect: oc logs deployment/evalhub -n evalhub"; continue; }
    report INFO "Job $job started at $(date -u +%FT%TZ)"
    misses=0 state=pending deadline=$((SECONDS + 4800))
    while [[ $state == pending || $state == running ]]; do
        ((SECONDS < deadline && misses < 10)) || stop FAIL "The run did not end in time or EvalHub stopped answering" "Inspect: oc get jobs,pods -n $PROJECT"
        sleep 15
        if evalhub "jobs/$job"; then misses=0 state=$(jq -r .status.state "$work/answer"); else misses=$((misses + 1)); fi
    done
    job=""
    if [[ $state == completed ]]; then report PASS "Completed at $(date -u +%FT%TZ)"; else report FAIL "Ended as $state" "Inspect the job in Develop & train, Evaluations."; fi
    [[ $(candidate) == "$measured" ]] || stop FAIL "The model changed during this run, or could not be read afterwards" "Do not use the run as evidence. Find out what changed, then rerun."
    jq -c '.results.benchmarks[]? | {id, mlflow_run_id, metrics}' "$work/answer"
    jq -r '.status.benchmarks[]?.error_message.message // empty' "$work/answer" | sed "s#$maas#<gateway>#g"
done
finish

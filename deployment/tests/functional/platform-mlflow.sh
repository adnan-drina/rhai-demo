#!/usr/bin/env bash
# Functional test of platform-mlflow. Run it with: ./deployment/deploy.sh test --component platform-mlflow
# Prove that MLflow stores a run, its metric and an artifact, returns them and refuses an account without permission. Uses your own login.
# Side effects: creates one experiment in the project model-evaluation, then deletes it with its artifact at every end. MLflow keeps deleted experiments until garbage collection.
#   Requests one token that expires after 10 minutes, for an account of another project.
test_platform_mlflow() {
    NAMESPACE=redhat-ods-applications experiment="" stored=""
    { printf 'Authorization: Bearer '; oc whoami --show-token; printf 'X-MLFLOW-WORKSPACE: model-evaluation\n'; } >"$work/token"
    { printf 'Authorization: Bearer ' && oc --request-timeout=15s create token default -n demo-sandbox --duration=10m && printf '\nX-MLFLOW-WORKSPACE: model-evaluation\n'; } >"$work/stranger" 2>"$work/error" ||
        stop FAIL "No token for the account without permission" "Check permissions, then rerun."
    # reach <service>: MLflow keeps runs in one server and artifacts in another. Each serves under its own name.
    reach() {
        server=$1
        forward "$NAMESPACE" "service/$server" 8443 || stop FAIL "The service $server could not be reached" "Run: ./deployment/deploy.sh validate --component platform-mlflow"
    }
    # call <method> <path> [<JSON>]: stop unless the server accepts it.
    call() {
        local code args=(--request "$1" --header "Content-Type: application/json")
        [[ -z ${3:-} ]] || args+=(--data "$3")
        code=$(call_service "$NAMESPACE" "$server" "/$server/api/2.0/$2" "$work/token" "${args[@]}") || code=none
        [[ $code == 200 ]] || stop FAIL "The service $server answered $code to $1 ${2%%\?*}" "Inspect: oc logs deployment/$server -c $server -n $NAMESPACE"
    }
    undo() {
        [[ -n $experiment ]] || return 0
        reach mlflow
        call POST mlflow/experiments/delete "$(jq -nc --arg id "$experiment" '{experiment_id: $id}')"
        [[ -z $stored ]] || { reach mlflow-artifacts; call DELETE "$artifacts/check.txt"; }
        report PASS "Removed the test experiment"
    }
    reach mlflow
    call POST mlflow/experiments/create "$(jq -nc --arg name "functional-test-$(date +%s)" '{name: $name}')"
    experiment=$(jq -r .experiment_id "$work/answer")
    call POST mlflow/runs/create "$(jq -nc --arg id "$experiment" --argjson now "$(date +%s)000" '{experiment_id: $id, start_time: $now}')"
    run=$(jq -r .run.info.run_id "$work/answer")
    # The address is public, and the path behind it is the same inside the cluster.
    artifacts=$(jq -r '.run.info.artifact_uri | capture("/mlflow-artifacts/api/2.0/(?<path>mlflow-artifacts/artifacts/.+)$").path // ""' "$work/answer")
    [[ -n $artifacts ]] || stop FAIL "The run does not use the artifact server" "Inspect: oc get mlflow mlflow -o yaml"
    call POST mlflow/runs/log-metric "$(jq -nc --arg id "$run" --argjson now "$(date +%s)000" '{run_id: $id, key: "answer", value: 42, timestamp: $now}')"
    call GET "mlflow/runs/get?run_id=$run"
    jq -e '.run.data.metrics[] | select(.key == "answer" and .value == 42)' "$work/answer" >/dev/null || stop FAIL "The metric was not returned" "Inspect the MLflow log."
    report PASS "MLflow stored and returned a run with its metric"
    reach mlflow-artifacts
    stored=true
    call PUT "$artifacts/check.txt" '{"check": "stored"}'
    call GET "$artifacts/check.txt"
    [[ $(<"$work/answer") == '{"check": "stored"}' ]] || stop FAIL "The artifact came back different" "Inspect the MLflow log and the bucket."
    report PASS "MLflow stored an artifact in object storage and returned it unchanged"
    code=$(call_service "$NAMESPACE" "$server" "/$server/api/2.0/$artifacts/check.txt" "$work/stranger") || code=none
    [[ $code == 403 ]] || stop FAIL "An account without permission got $code instead of 403 for the artifact" "Inspect: oc logs deployment/mlflow-artifacts -c mlflow-artifacts -n $NAMESPACE"
    report PASS "The artifact server refuses an account without permission in the project"
    completed
}

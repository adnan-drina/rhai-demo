#!/usr/bin/env bash
# Functional test of platform-mlflow. Run it with: ./deployment/deploy.sh test --component platform-mlflow
# Prove that MLflow stores a run, its metric and an artifact and returns them. Uses your own login.
# Side effects: creates one experiment in the project model-evaluation, then deletes it. MLflow keeps deleted experiments until garbage collection.
test_platform_mlflow() {
    NAMESPACE=redhat-ods-applications
    { printf 'Authorization: Bearer '; oc whoami --show-token; printf 'X-MLFLOW-WORKSPACE: model-evaluation\n'; } >"$work/token"
    forward "$NAMESPACE" service/mlflow 8443 || stop FAIL "MLflow could not be reached" "Run: ./deployment/deploy.sh validate --component platform-mlflow"
    # call <method> <path> [<JSON>]: stop unless MLflow accepts it.
    call() {
        local code args=(--request "$1" --header "Content-Type: application/json")
        [[ -z ${3:-} ]] || args+=(--data "$3")
        code=$(call_service "$NAMESPACE" mlflow "/mlflow/api/2.0/$2" "$work/token" "${args[@]}") || code=none
        [[ $code == 200 ]] || stop FAIL "MLflow answered $code to $1 ${2%%\?*}" "Inspect: oc logs deployment/mlflow -c mlflow -n $NAMESPACE"
    }
    call POST mlflow/experiments/create "$(jq -nc --arg name "functional-test-$(date +%s)" '{name: $name}')"
    experiment=$(jq -r .experiment_id "$work/answer")
    call POST mlflow/runs/create "$(jq -nc --arg id "$experiment" --argjson now "$(date +%s)000" '{experiment_id: $id, start_time: $now}')"
    run=$(jq -r .run.info.run_id "$work/answer")
    artifacts=$(jq -r '.run.info.artifact_uri | sub("^mlflow-artifacts:/*"; "")' "$work/answer")
    call POST mlflow/runs/log-metric "$(jq -nc --arg id "$run" --argjson now "$(date +%s)000" '{run_id: $id, key: "answer", value: 42, timestamp: $now}')"
    call GET "mlflow/runs/get?run_id=$run"
    jq -e '.run.data.metrics[] | select(.key == "answer" and .value == 42)' "$work/answer" >/dev/null || stop FAIL "The metric was not returned" "Inspect the MLflow log."
    report PASS "MLflow stored and returned a run with its metric"
    call PUT "mlflow-artifacts/artifacts/$artifacts/check.txt" '{"check": "stored"}'
    call GET "mlflow-artifacts/artifacts/$artifacts/check.txt"
    [[ $(<"$work/answer") == '{"check": "stored"}' ]] || stop FAIL "The artifact came back different" "Inspect the MLflow log and the bucket."
    report PASS "MLflow stored an artifact in object storage and returned it unchanged"
    call DELETE "mlflow-artifacts/artifacts/$artifacts/check.txt"
    call POST mlflow/experiments/delete "$(jq -nc --arg id "$experiment" '{experiment_id: $id}')"
    report PASS "Removed the test experiment"
    finish
}

#!/usr/bin/env bash
# Functional test of platform-observability. Run it with: ./deployment/deploy.sh test --component platform-observability
# Prove that a trace reaches Tempo through the collector of OpenShift AI and that metrics are collected, also from a running GPU. Uses your own login.
# Side effects: stores one synthetic trace without content, which expires with the retention.
test_platform_observability() {
    NS=redhat-ods-monitoring TEMPO=tempo-data-science-tempomonolithic-gateway METRICS=data-science-prometheus-namespace-proxy
    trace=$(openssl rand -hex 16) now=$(date +%s)
    jq -nc --arg trace "$trace" --arg span "${trace:0:16}" --arg now "$now" '{resourceSpans: [{resource: {attributes: [{key: "service.name", value: {stringValue: "functional-test"}}]},
        scopeSpans: [{scope: {name: "functional-test"}, spans: [{traceId: $trace, spanId: $span, name: "round-trip", kind: 1,
            startTimeUnixNano: "\($now)000000000", endTimeUnixNano: "\($now)001000000"}]}]}]}' >"$work/trace"
    # The certificate of the collector names its headless service.
    forward "$NS" service/data-science-collector-collector 4318 || stop FAIL "The collector could not be reached" "Run: ./deployment/deploy.sh validate --component platform-observability"
    code=$(call_service "$NS" data-science-collector-collector-headless /v1/traces "" --header "Content-Type: application/json" --data "@$work/trace") || code=none
    [[ $code == 200 ]] && jq -e '((.partialSuccess.rejectedSpans // 0) | tonumber) == 0' "$work/answer" >/dev/null ||
        stop FAIL "The collector answered $code to a trace" "Inspect: oc logs statefulset/data-science-collector-collector -n $NS"

    { printf 'Authorization: Bearer '; oc whoami --show-token; } >"$work/token"
    { cat "$work/token"; echo "X-Scope-OrgID: $NS"; } >"$work/tenant"
    forward "$NS" "service/$TEMPO" 8080 || stop FAIL "Tempo could not be reached" "Run: ./deployment/deploy.sh validate --component platform-observability"
    # Tempo returns the ID as Base64.
    want=$(openssl base64 -A < <(for ((i = 0; i < 32; i += 2)); do printf "\\x${trace:i:2}"; done))
    stored() {
        code=$(call_service "$NS" "$TEMPO" "/api/traces/v1/$NS/tempo/api/traces/$trace" "$work/tenant") || code=none
        [[ $code == 200 ]] && jq -e --arg want "$want" --arg hex "$trace" 'any((.batches // .resourceSpans // [])[].scopeSpans[]?.spans[]?; .traceId | IN($want, $hex))' "$work/answer" >/dev/null
    }
    WAIT_SECONDS=60 wait_for stored || stop FAIL "The collector accepted a trace, but Tempo does not return it (status $code)" "Inspect the log of the collector for refused exports to Tempo."
    report PASS "A synthetic trace came back from Tempo through the collector with the same ID"

    # metric <namespace> <query>: a sample from the last two minutes exists.
    metric() {
        code=$(call_service "$NS" "$METRICS" /api/v1/query "$work/token" --get --data-urlencode "namespace=$1" --data-urlencode "query=$2") || code=none
        [[ $code == 200 ]] && jq -e '.data.result | length > 0' "$work/answer" >/dev/null
    }
    forward "$NS" "service/$METRICS" 8443 || stop FAIL "The metrics could not be reached" "Run: ./deployment/deploy.sh validate --component platform-observability"
    metric "$NS" 'up == 1 and time() - timestamp(up) < 120' || stop FAIL "No current metric was returned (status $code)" "Inspect: oc get servicemonitors.monitoring.rhobs -n $NS"
    report PASS "Prometheus returned metrics from the last two minutes"
    gpus=$(read_list Node | jq '[.items[] | select(((.status.allocatable["nvidia.com/gpu"] // "0") | tonumber) > 0)] | length') || stop PENDING "Nodes could not be read" "Resolve access, then rerun."
    if ((gpus == 0)); then report PENDING "No GPU is running, so its metrics are not tested" "Start it with ./deployment/deploy.sh gpu resume, after approval of the cost."
    # OpenShift AI collects these itself and stores them under its own project.
    elif metric "$NS" 'DCGM_FI_DEV_GPU_UTIL'; then report PASS "Prometheus returned the utilization of the GPU"
    else report FAIL "Prometheus has no GPU utilization (status $code)" "Compare gitops/platform/components/gpu-operator-certified/instance/gpu-metrics.yaml with the metric names in the collector: oc get opentelemetrycollectors data-science-collector -n $NS -o yaml"; fi
    completed
}

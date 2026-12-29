#!/usr/bin/env bash
# Functional test of platform-observability. Run it with: ./deployment/deploy.sh test --component platform-observability
# Prove that a trace reaches Tempo through the collector of OpenShift AI and that the utilization of the running GPU reaches Prometheus. Uses your own login. Needs a running GPU.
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

    # OpenShift AI collects the metrics of the GPU itself and stores them under its own project. A recent sample from the current worker shows the whole way.
    node=$(read_list Node | jq -r '[.items[] | select(((.status.allocatable["nvidia.com/gpu"] // "0") | tonumber) > 0) | .metadata.name][0] // ""') || stop PENDING "Nodes could not be read" "Resolve access, then rerun."
    [[ -n $node ]] || stop PENDING "No GPU is running, so its metrics are not tested" "Start it with ./deployment/deploy.sh gpu resume, after approval of the cost."
    forward "$NS" "service/$METRICS" 8443 || stop FAIL "The metrics could not be reached" "Run: ./deployment/deploy.sh validate --component platform-observability"
    sampled() {
        code=$(call_service "$NS" "$METRICS" /api/v1/query "$work/token" --get --data-urlencode "namespace=$NS" --data-urlencode "query=time() - timestamp(DCGM_FI_DEV_GPU_UTIL{node=\"$node\"}) < 120") || code=none
        [[ $code == 200 ]] && jq -e '.data.result | length > 0' "$work/answer" >/dev/null
    }
    WAIT_SECONDS=120 wait_for sampled || stop FAIL "Prometheus has no utilization of the current GPU from the last two minutes (status $code)" "Compare gitops/platform/components/gpu-operator-certified/instance/gpu-metrics.yaml with the metric names in the collector: oc get opentelemetrycollectors data-science-collector -n $NS -o yaml"
    report PASS "Prometheus returned the utilization of the current GPU from the last two minutes"
    completed
}

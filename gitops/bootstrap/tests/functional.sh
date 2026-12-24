#!/usr/bin/env bash
# Prove that Argo CD reconciles from Git: repository access, revision, tracking and self-healing.
# Usage: ./gitops/bootstrap/tests/functional.sh [--revision <full commit SHA>]
#        ./gitops/bootstrap/tests/functional.sh --remove
#
# Side effects: registers the Application bootstrap-smoke-test, which creates one namespace with one ConfigMap, then edits
# that ConfigMap to test self-healing. The Application stays until --remove, which deletes it and its test resources.
# Test identity: the logged-in administrator. Its manifests must be published in the approved repository first.
# Without --revision it follows refs/heads/main, which must contain a commit that you name. Reruns are safe. Exit codes: 0 passed, 1 failed, 2 pending.
set -euo pipefail
# shellcheck source=../common.sh
source "$(dirname "${BASH_SOURCE[0]}")/../common.sh"

APP=bootstrap-smoke-test
usage() { echo "Usage: ${0##*/} [--revision <full commit SHA> | --remove]"; }
revision="" remove=""
case "${1:-}" in
    "") ;;
    --revision) revision=${2:-}; [[ $# == 2 && $revision =~ ^[0-9a-f]{40}$ ]] || { usage >&2; finished=true; exit 1; } ;;
    --remove) remove=true; [[ $# == 1 ]] || { usage >&2; finished=true; exit 1; } ;;
    *) usage >&2; finished=true; exit 1 ;;
esac

application() { read_resource Application.v1alpha1.argoproj.io "$APP" "$INSTANCE_NS"; }
configmap() { read_resource ConfigMap "$APP" "$APP"; }

echo "OpenShift GitOps functional test"
guard
live=$(application) || stop FAIL "Applications could not be read" "Resolve access, then rerun."
if [[ $live != null && $(jq -r '.metadata.labels["app.kubernetes.io/managed-by"] // ""' <<<"$live") != "$MARKER" ]]; then
    stop FAIL "Another Application named $APP exists" "Identify its owner. This test changes nothing."
fi

if [[ -n $remove ]]; then
    if [[ $live != null ]]; then
        oc --request-timeout=15s delete application.argoproj.io "$APP" -n "$INSTANCE_NS" --wait=false >/dev/null 2>"$work/error" ||
            stop FAIL "The test Application could not be deleted" "Check permissions, then rerun."
    fi
    gone() { [[ $(application) == null && $(read_resource Namespace "$APP") == null ]]; }
    wait_for gone || stop PENDING "The test resources are still being removed" "Inspect: oc get application $APP -n $INSTANCE_NS"
    report PASS "The test Application, namespace and ConfigMap are gone"
    finish
fi

# A namespace of this name without the test Application belongs to someone else.
if [[ $live == null && $(read_resource Namespace "$APP") != null ]]; then
    stop FAIL "Namespace $APP exists without the test Application" "Identify its owner. This test adopts nothing."
fi

want=$(ruby -ryaml -rjson -e 'puts JSON.generate(YAML.safe_load(File.read(ARGV[0])))' "$bootstrap/tests/smoke-test/application.yaml")
repository=$(jq -r .spec.source.repoURL <<<"$want")
expected=$(git ls-remote "$repository" refs/heads/main 2>/dev/null | cut -f1) || expected=""
[[ -n $expected ]] || stop PENDING "The published revision of main could not be read" "Check access to GitHub, then rerun."
if [[ -n $revision ]]; then
    require_published "$revision" "$expected"
    want=$(jq -c --arg revision "$revision" '.spec.source.targetRevision = $revision' <<<"$want")
    expected=$revision
fi

guard
oc --request-timeout=30s apply --server-side --field-manager="$MARKER" -f - <<<"$want" >/dev/null 2>"$work/error" ||
    stop FAIL "The test Application could not be registered" "Run validate.sh first."
report PASS "Registered Application $APP"

status=""
synced() {
    status=$(application | jq -r '"\(.status.sync.status // "Unknown") \(.status.health.status // "Unknown") \(.status.sync.revision // "none")"
        + ([.status.conditions[]? | select(.type | test("Error$")) | .type] | unique | map(" " + .) | join(""))') || return 1
    [[ $status == "Synced Healthy $expected" ]]
}
wait_for synced || stop FAIL "The Application did not reach the expected revision: $status" \
    "Check that gitops/bootstrap/tests/smoke-test/manifests is published at that revision and that Argo CD can reach GitHub."
report PASS "Argo CD read the repository and reports Synced and Healthy at ${expected:0:12}"

live=$(configmap)
tracking=$(jq -r '.metadata.annotations // {} | "\(.["argocd.argoproj.io/tracking-id"] // "none") \(.["argocd.argoproj.io/installation-id"] // "none")"' <<<"$live")
if [[ $tracking == "$APP:/ConfigMap:$APP/$APP rhai-demo" ]]; then
    report PASS "The ConfigMap is tracked by annotation and installation ID"
else
    report FAIL "Unexpected resource tracking: $tracking" "Run validate.sh and compare the Argo CD settings."
fi

message=$(jq -r .data.message <<<"$live")
oc --request-timeout=15s patch configmap "$APP" -n "$APP" --type merge -p '{"data":{"message":"Changed by the self-heal test"}}' >/dev/null 2>"$work/error" ||
    stop FAIL "The test ConfigMap could not be changed" "Check permissions, then rerun."
healed() { [[ $(configmap | jq -r .data.message) == "$message" ]]; }
if wait_for healed; then
    report PASS "Argo CD reverted a manual change"
else
    report FAIL "Argo CD did not revert a manual change" "Check the Application’s sync policy and events."
fi
finish

#!/usr/bin/env bash
# Functional test of OpenShift GitOps. Run it with: ./deployment/deploy.sh test bootstrap
# Prove that Argo CD reconciles from Git: repository access, revision, tracking and self-healing.
# Usage: test bootstrap [--revision <full commit SHA> | --remove]
# Side effects: registers the Application bootstrap-smoke-test, which creates one namespace with one ConfigMap, then edits that ConfigMap to
#   test self-healing. The Application stays until --remove, which deletes it and its test resources. Without --revision it follows main.
# Test identity: the logged-in administrator. Its manifests must be published in the approved repository first.
test_bootstrap() {
    APP=bootstrap-smoke-test
    revision="" remove=""
    case "${1:-}" in
        "") ;;
        --revision) revision=${2:-}; [[ $# == 2 && $revision =~ ^[0-9a-f]{40}$ ]] || bad_usage ;;
        --remove) remove=true; [[ $# == 1 ]] || bad_usage ;;
        *) bad_usage ;;
    esac

    application() { read_resource Application.v1alpha1.argoproj.io "$APP" "$INSTANCE_NS"; }
    configmap() { read_resource ConfigMap "$APP" "$APP"; }

    echo "OpenShift GitOps functional test"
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
        wait_for gone || stop PENDING "The test resources are still being removed" "Inspect: oc get applications.argoproj.io $APP -n $INSTANCE_NS"
        report PASS "The test Application, namespace and ConfigMap are gone"
        completed
    fi

    # A namespace of this name without the test Application belongs to someone else.
    if [[ $live == null && $(read_resource Namespace "$APP") != null ]]; then
        stop FAIL "Namespace $APP exists without the test Application" "Identify its owner. This test adopts nothing."
    fi

    want=$(ruby -ryaml -rjson -e 'puts JSON.generate(YAML.safe_load(File.read(ARGV[0])))' "$root/deployment/tests/functional/bootstrap-smoke-test/application.yaml")
    repository=$(jq -r .spec.source.repoURL <<<"$want")
    if [[ -n $revision ]]; then
        want=$(jq -c --arg revision "$revision" '.spec.source.targetRevision = $revision' <<<"$want")
        expected=$revision
    else
        expected=$(git ls-remote "$repository" refs/heads/main 2>/dev/null | cut -f1) || expected=""
        [[ -n $expected ]] || stop PENDING "The published revision of main could not be read" "Check access to GitHub, then rerun."
    fi

    oc --request-timeout=30s apply --server-side --field-manager="$MARKER" -f - <<<"$want" >/dev/null 2>"$work/error" ||
        stop FAIL "The test Application could not be registered" "Run: ./deployment/deploy.sh validate bootstrap"
    report PASS "Registered Application $APP"

    status=""
    synced() {
        status=$(application | jq -r '"\(.status.sync.status // "Unknown") \(.status.health.status // "Unknown") \(.status.sync.revision // "none")"
            + ([.status.conditions[]? | select(.type | test("Error$")) | .type] | unique | map(" " + .) | join(""))') || return 1
        [[ $status == "Synced Healthy $expected" ]]
    }
    wait_for synced || stop FAIL "The Application did not reach the expected revision: $status" \
        "Check that deployment/tests/functional/bootstrap-smoke-test/manifests is published at that revision and that Argo CD can reach GitHub."
    report PASS "Argo CD read the repository and reports Synced and Healthy at ${expected:0:12}"

    live=$(configmap)
    tracking=$(jq -r '.metadata.annotations // {} | "\(.["argocd.argoproj.io/tracking-id"] // "none") \(.["argocd.argoproj.io/installation-id"] // "none")"' <<<"$live")
    if [[ $tracking == "$APP:/ConfigMap:$APP/$APP rhai-demo" ]]; then
        report PASS "The ConfigMap is tracked by annotation and installation ID"
    else
        report FAIL "Unexpected resource tracking: $tracking" "Run ./deployment/deploy.sh validate bootstrap and compare the Argo CD settings."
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
    completed
}

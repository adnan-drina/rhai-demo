#!/usr/bin/env bash
# Functional test of platform-object-storage. Run it with: ./deployment/deploy.sh test --component platform-object-storage
# Prove that a consumer can claim a bucket, store an object, read it back and that nobody reads it without credentials.
# Side effects: creates one ObjectBucketClaim with a bucket in openshift-storage and deletes both at the end, also after a failure.
test_platform_object_storage() {
    NS=openshift-storage name=functional-test-$(date +%s)
    remove() {
        guard
        oc --request-timeout=60s delete objectbucketclaims.objectbucket.io "$name" -n "$NS" --ignore-not-found >/dev/null 2>"$work/error" ||
            report FAIL "The test bucket $name could not be removed" "Delete the ObjectBucketClaim $name in $NS."
    }
    quit() { remove; stop "$@"; }
    jq -nc --arg name "$name" --arg ns "$NS" '{apiVersion: "objectbucket.io/v1alpha1", kind: "ObjectBucketClaim", metadata: {name: $name, namespace: $ns, labels: {"app.kubernetes.io/managed-by": "rhai-demo"}},
        spec: {generateBucketName: $name, storageClassName: "openshift-storage.noobaa.io"}}' | oc --request-timeout=15s create -f - >/dev/null 2>"$work/error" ||
        stop FAIL "The test bucket could not be claimed" "Run: ./deployment/deploy.sh validate --component platform-object-storage"
    bound() { read_resource ObjectBucketClaim.v1alpha1.objectbucket.io "$name" "$NS" | jq -e '.status.phase == "Bound"' >/dev/null; }
    wait_for bound || quit FAIL "The bucket claim was not bound" "Inspect the log of the noobaa-operator Deployment in $NS."
    report PASS "The gateway created a bucket for a claim"
    bucket=$(read_resource ConfigMap "$name" "$NS" | jq -re .data.BUCKET_NAME) || quit FAIL "The claim names no bucket" "Inspect the ConfigMap $name in $NS."
    # curl reads the credentials from a protected file, so they never appear in a command line.
    read_resource Secret "$name" "$NS" | jq -re '.data | map_values(@base64d) | "user = \"\(.AWS_ACCESS_KEY_ID):\(.AWS_SECRET_ACCESS_KEY)\"\naws-sigv4 = \"aws:amz:us-east-1:s3\""' >"$work/s3" ||
        quit FAIL "The claim has no credentials" "Inspect the claim $name in $NS."
    forward "$NS" service/s3 443 || quit FAIL "The object gateway could not be reached" "Inspect: oc get service s3 -n $NS"
    # expect <code> <finding> [<curl option>...]
    expect() {
        local code want=$1 finding=$2
        shift 2
        code=$(call_service "$NS" s3 "/$bucket/check.txt" "" "$@") || code=none
        [[ $code == "$want" ]] || quit FAIL "Expected status $want and got $code: $finding" "Inspect the log of the noobaa-endpoint Deployment in $NS."
    }
    expect 200 "The bucket accepts an object" --config "$work/s3" --request PUT --data-binary "synthetic test data"
    expect 200 "The bucket returns the object" --config "$work/s3"
    [[ $(<"$work/answer") == "synthetic test data" ]] || quit FAIL "The object came back different" "Inspect the backing store."
    report PASS "The bucket stored an object and returned it unchanged"
    expect 403 "A request without credentials is rejected"
    report PASS "The gateway rejects a request without credentials"
    expect 204 "The object is deleted" --config "$work/s3" --request DELETE
    remove
    report PASS "Removed the test bucket"
    completed
}

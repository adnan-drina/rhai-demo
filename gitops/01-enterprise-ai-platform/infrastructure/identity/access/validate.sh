#!/usr/bin/env bash
# Check the demo users, their groups and what each may do. Read-only. Does not sign in.
# Usage: validate.sh [--readiness]   Both forms run the same checks. Normally called by the shared validate.sh.
# Exit codes: 0 passed, 1 failed, 2 pending.
set -euo pipefail
# shellcheck source=../../../../../deployment/scripts/components.sh
source "$(dirname "${BASH_SOURCE[0]}")/../../../../../deployment/scripts/components.sh"
guard
members=$(read_resource Group.v1.user.openshift.io rhods-admins | jq -r '.users // [] | join(" ")') || members=""
if [[ " $members " == *" ai-admin "* ]]; then report PASS "ai-admin is an OpenShift AI administrator"; else
    report PENDING "ai-admin is not in the group rhods-admins" "Rerun deploy.sh --component platform-access."; fi
# may <user> <groups> <verb> <group/resource> <namespace>: yes, no or unreadable. A review asks the API server and changes nothing.
may() {
    jq -nc --arg user "$1" --arg groups "$2" --arg verb "$3" --arg resource "$4" --arg ns "$5" '{apiVersion: "authorization.k8s.io/v1", kind: "SubjectAccessReview",
        spec: {user: $user, groups: ($groups | split(" ") + ["system:authenticated", "system:authenticated:oauth"]),
               resourceAttributes: {namespace: $ns, verb: $verb, group: ($resource | split("/")[0]), resource: ($resource | split("/")[1])}}}' |
        oc --request-timeout=15s create -f - -o json 2>"$work/error" | jq -r 'if .status.allowed then "yes" else "no" end' || echo unreadable
}
absent=" "
for namespace in demo-sandbox private-models model-evaluation; do
    found=$(read_resource Namespace "$namespace" | jq -r 'if . == null then "absent" else "present" end') || found=unreadable
    if [[ $found == present ]]; then report PASS "The project $namespace exists"; else
        absent="$absent$namespace "
        report PENDING "The project $namespace is $found" "Run deploy.sh --component platform-access."; fi
done
while IFS='|' read -r user groups verb resource namespace want text <&3; do
    [[ $absent != *" $namespace "* ]] || continue
    answer=$(may "$user" "$groups" "$verb" "$resource" "$namespace")
    if [[ $answer == "$want" ]]; then report PASS "$user $text"
    elif [[ $answer == unreadable ]]; then report PENDING "The permissions of $user could not be read" "Resolve access, then rerun."
    else report FAIL "Expected, but not true: $user $text" "Inspect the RoleBindings in $namespace."; fi
done 3<<'LIST'
ai-admin|rhods-admins|create|apps/deployments|private-models|yes|can manage private models
ai-developer|ai-developers|create|apps/deployments|demo-sandbox|yes|can work in demo-sandbox
ai-developer|ai-developers|get|serving.kserve.io/llminferenceservices|private-models|no|cannot read or call private models
ai-developer|ai-developers|create|apps/deployments|model-evaluation|no|cannot change workloads in model-evaluation
ai-developer|ai-developers|get|/secrets|private-models|no|cannot read secrets of private models
LIST
if [[ $absent == *" demo-sandbox "* ]]; then finish; fi
workloads=$(read_list Pod,Deployment.v1.apps,StatefulSet.v1.apps demo-sandbox | jq '.items | length') || workloads=unreadable
case "$workloads" in
    0) report PASS "demo-sandbox is empty" ;;
    unreadable) report PENDING "demo-sandbox could not be read" "Resolve access, then rerun." ;;
    *) report INFO "demo-sandbox holds $workloads workload(s) from a demonstration" ;;
esac
finish

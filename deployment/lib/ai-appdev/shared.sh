#!/usr/bin/env bash
# What every step of this solution needs: Secrets that are created once, the addresses that OpenShift assigns, and links to them in the application menu. Source it.

# ai_appdev_has_secret <name> <namespace>: it exists, so it stays as it is. A failed read stops the step, because creating it again could register an application twice.
ai_appdev_has_secret() {
    local found
    found=$(read_resource Secret "$1" "$2") || stop FAIL "The Secret $1 could not be read" "Resolve access to $2, then rerun."
    [[ $found != null ]] && report INFO "The Secret $1 exists and stays unchanged"
}
# ai_appdev_create_secret <name> <namespace> [<labels and annotations as JSON>]: create it from the JSON object on standard input. Refuses an empty or missing value.
# Returns 1 on any problem. It runs at the end of a pipe, where only the caller can stop the step.
# The values go through pipes only, because arguments are visible to other processes.
ai_appdev_create_secret() {
    local metadata=${3:-}
    guard
    jq -ce --arg name "$1" --arg namespace "$2" --argjson metadata "${metadata:-null}" 'select(all(.[]; (. // "") != ""))
        | {apiVersion: "v1", kind: "Secret", type: "Opaque", stringData: .,
           metadata: ($metadata + {$name, $namespace} | .labels += {"app.kubernetes.io/managed-by": "rhai-demo"})}' |
        oc --request-timeout=15s create -f - >/dev/null 2>"$work/error" || return 1
    report PASS "Created the Secret $1"
}
# ai_appdev_route_host <name> <namespace>: the host that OpenShift assigned to a Route. Fails until the router serves it.
ai_appdev_route_host() {
    read_resource Route.v1.route.openshift.io "$1" "$2" |
        jq -re '. as $route | first($route.status.ingress[]? | select(.host == $route.spec.host and any(.conditions[]?; .type == "Admitted" and .status == "True")) | .host)'
}
# ai_appdev_menu_link <component> <host> <path of its icon>: apply console-link.yaml of this component with the address, which Git cannot hold.
# A link of the same name that does not carry our label belongs to somebody else, so it stays as it is.
ai_appdev_menu_link() {
    local file=gitops/solutions/ai-appdev/components/$1/console-link.yaml name found
    oc patch --local --filename "$root/$file" --type=merge --output=json --patch "$(jq -nc --arg url "https://$2" --arg icon "$3" \
        '{spec: {href: $url, applicationMenu: {imageURL: "\($url)/\($icon)"}}}')" >"$work/link" 2>"$work/error" ||
        stop FAIL "The menu link of $1 could not be prepared" "Inspect: $file"
    name=$(jq -r .metadata.name "$work/link")
    found=$(read_resource ConsoleLink.v1.console.openshift.io "$name") || stop FAIL "The ConsoleLink $name could not be read" "Check permissions, then rerun."
    if jq -e '. != null and .metadata.labels["app.kubernetes.io/managed-by"] != "rhai-demo"' <<<"$found" >/dev/null; then
        report INFO "Somebody else manages the ConsoleLink $name, so it stays unchanged"
        return
    fi
    apply "$work/link" ConsoleLink
    report PASS "The application menu links to $1"
}

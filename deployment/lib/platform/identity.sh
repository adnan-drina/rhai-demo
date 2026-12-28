#!/usr/bin/env bash
# The demo users ai-admin and ai-developer, clients for the sign-in through Keycloak, and the storage connections of demo-sandbox.
# Source it. A step carries the ID of its component, and commands/step.sh runs it. The README of the component says why it is needed.

# sandbox_claims: the name of each bucket claim of demo-sandbox in Git, from stage 06 on. Object storage comes after the projects.
sandbox_claims() { desired platform-access | jq -r 'select(.kind == "ObjectBucketClaim") | .metadata.name'; }
# sandbox_connection <claim>: the connection that OpenShift AI needs for this bucket, built from what the claim generated. Holds credentials.
# Prints nothing while the claim is not bound. The labels and annotations are those that the dashboard gives its own connections. The claim names it.
sandbox_connection() {
    local claim settings keys
    claim=$(read_resource ObjectBucketClaim.v1alpha1.objectbucket.io "$1" demo-sandbox) &&
        settings=$(read_resource ConfigMap "$1" demo-sandbox) && keys=$(read_resource Secret "$1" demo-sandbox) || return 1
    printf '%s\n' "$claim" "$settings" "$keys" | jq -sc '. as [$claim, $settings, $keys] | select($claim.status.phase == "Bound" and $settings != null and $keys != null)
        | {apiVersion: "v1", kind: "Secret", type: "Opaque", metadata: {name: "\($claim.metadata.name)-storage", namespace: "demo-sandbox",
             labels: {"app.kubernetes.io/managed-by": "rhai-demo", "opendatahub.io/dashboard": "true", "opendatahub.io/managed": "true"},
             annotations: (($claim.metadata.annotations | with_entries(select(.key | IN("openshift.io/display-name", "openshift.io/description"))))
               + {"opendatahub.io/connection-type-ref": "s3", "opendatahub.io/connection-type": "s3", "opendatahub.io/connection-type-protocol": "s3"})},
           data: ($keys.data + ({AWS_S3_ENDPOINT: "https://\($settings.data.BUCKET_HOST):\($settings.data.BUCKET_PORT)", AWS_S3_BUCKET: $settings.data.BUCKET_NAME,
             AWS_DEFAULT_REGION: "us-east-1"} | map_values(@base64)))}'
}
# connection_state <claim>: absent, current, or different when somebody edited it or the claim has new keys. Compares it with $connection.
connection_state() {
    local found
    found=$(read_resource Secret "$1-storage" demo-sandbox) || return 1
    printf '%s\n' "$found" "$connection" | jq -sr 'if .[0] == null then "absent" elif .[0].data == .[1].data then "current" else "different" end'
}
# connect_sandbox <claim>: create that connection unless it exists. Never changes one that does, because its users may have edited it.
connect_sandbox() {
    local claim=$1 connection state
    bound() { connection=$(sandbox_connection "$claim") && [[ -n $connection ]]; }
    wait_for bound || stop PENDING "The bucket $claim is not ready" "Inspect: oc describe objectbucketclaim $claim -n demo-sandbox"
    state=$(connection_state "$claim") || stop FAIL "The connection to the bucket $claim could not be read" "Resolve access, then rerun."
    if [[ $state == current ]]; then report PASS "The connection to the bucket $claim exists and stays unchanged"; return; fi
    # Validation then reports it as pending, so a person reviews it.
    if [[ $state == different ]]; then report INFO "The connection to the bucket $claim differs from it and stays unchanged"; return; fi
    guard
    printf '%s' "$connection" | oc --request-timeout=15s create -f - >/dev/null 2>"$work/error" || stop FAIL "The connection to the bucket $claim could not be created" "Check permissions, then rerun."
    report PASS "Created the connection to the bucket $claim"
}

# ---- Keycloak of RHDP ----
REALM=sso
# keycloak <script> [<argument>...]: run a script in the Keycloak pod, signed in as its bootstrap administrator. The pod already holds those
# credentials, so nobody has to supply them. RHDP serves Keycloak over HTTPS only, with a certificate for its service from the CA that
# OpenShift mounts into every pod. The password of the store that holds this CA protects nothing secret. The session is removed at the end.
keycloak() {
    local script=$1
    shift
    oc --request-timeout=60s exec -i -n keycloak statefulset/keycloak -- bash -c '
        set -euo pipefail
        session=$(mktemp -d); trap "rm -rf $session" EXIT
        admin() { /opt/keycloak/bin/kcadm.sh "$@" --config "$session/config"; }
        { keytool -importcert -noprompt -alias service-ca -file /var/run/secrets/kubernetes.io/serviceaccount/service-ca.crt -keystore "$session/ca" -storepass changeit
          admin config truststore --trustpass changeit "$session/ca"
          KC_CLI_PASSWORD=$KC_BOOTSTRAP_ADMIN_PASSWORD admin config credentials --server https://keycloak.keycloak.svc:8443 --realm master \
            --user "$KC_BOOTSTRAP_ADMIN_USERNAME"; } </dev/null >/dev/null
        '"$script" keycloak "$@" 2>"$work/error"
}
# keycloak_client <client ID> <callback address>: give an application a client for the sign-in through Keycloak. A step of a solution calls it.
# Prints {issuer, secret} and nothing else, so send the output through a pipe. Findings go to stderr, and any problem returns 1.
# The client allows the authorization code flow with PKCE and this one callback only. Side effect: creates it if it does not exist.
#   Stops if it exists with other settings. Never changes a client, and never touches another one.
keycloak_client() {
    local wanted found state issuer
    issuer=$(read_resource OAuth.v1.config.openshift.io cluster | jq -re 'first(.spec.identityProviders[]? | select(.type == "OpenID") | .openID.issuer)') ||
        { report FAIL "OpenShift names no address for the sign-in through Keycloak" "Inspect: oc get oauth cluster" >&2; return 1; }
    wanted=$(jq -nc --arg id "$1" --arg callback "$2" '{clientId: $id, enabled: true, protocol: "openid-connect", publicClient: false, clientAuthenticatorType: "client-secret",
        standardFlowEnabled: true, implicitFlowEnabled: false, directAccessGrantsEnabled: false, serviceAccountsEnabled: false, redirectUris: [$callback],
        attributes: {"pkce.code.challenge.method": "S256", "id.token.signed.response.alg": "RS256"}}')
    # client_state: absent, current or different. $found holds the client with its secret, so never print it.
    client_state() {
        # shellcheck disable=SC2016 # The pod expands it.
        found=$(keycloak 'admin get clients --target-realm "$1" --query clientId="$2"' "$REALM" "$1" </dev/null) &&
            state=$(printf '%s\n' "$wanted" "$found" | jq -sr '.[0] as $wanted | first(.[1][] | select(.clientId == $wanted.clientId)) // null
                | if . == null then "absent" elif . as $found | all($wanted | paths(type != "object" and type != "array") as $p | getpath($p) == ($found | getpath($p)); .)
                    and ($found.redirectUris | length) == 1 then "current" else "different" end')
    }
    client_state "$1" || { report FAIL "The clients of Keycloak could not be read" "Run: oc get pods,services -n keycloak" >&2; return 1; }
    if [[ $state == absent ]]; then
        guard >&2
        # shellcheck disable=SC2016
        printf '%s' "$wanted" | keycloak 'admin create clients --target-realm "$1" --file -' "$REALM" >/dev/null && client_state "$1" ||
            { report FAIL "The Keycloak client $1 could not be created" "Open the realm $REALM in the Keycloak console, then rerun." >&2; return 1; }
    fi
    [[ $state == current ]] || { report FAIL "The Keycloak client $1 has other settings and stays unchanged" "Compare its flows, PKCE and callback in the Keycloak console. Decide who owns it." >&2; return 1; }
    printf '%s' "$found" | jq -ce --arg id "$1" --arg issuer "$issuer" 'first(.[] | select(.clientId == $id)) | select((.secret // "") != "") | {issuer: $issuer, secret}'
}

# Create the demo users in the Keycloak that RHDP provides, and the connections to the buckets of demo-sandbox.
# Reads RHOAI_ADMIN_PASSWORD and RHOAI_DEVELOPER_PASSWORD from .env, and only for a user that does not exist yet. Git fixes the names of the users,
# because groups and permissions use them. RHOAI_ADMIN_USER and RHOAI_DEVELOPER_USER in .env must agree with it and cannot choose others.
# Side effects: creates the missing users and adds ai-admin to the OpenShift group rhods-admins. Never changes an existing user, a password,
#   the realm, the OAuth configuration or the RHDP administrator. Creates one Secret for each bucket of demo-sandbox if it does not exist.
#   None is a manifest, because Git holds no credentials.
configure_platform_access() {
    for item in ai-admin:RHOAI_ADMIN_USER ai-developer:RHOAI_DEVELOPER_USER; do
        name=$(read_setting "${item#*:}")
        [[ -z $name || $name == "${item%%:*}" ]] || stop FAIL "${item#*:} in .env is not ${item%%:*}, the demo user that Git defines" "Correct .env, then rerun."
    done
    if [[ $(read_resource StatefulSet.v1.apps keycloak keycloak) == null ]]; then
        stop FAIL "This cluster has no Keycloak from RHDP" "Decide with the owner how demo users sign in."
    fi
    if [[ ${1:-} == --plan ]]; then
        report INFO "Would create ai-admin and ai-developer in Keycloak if they do not exist, and add ai-admin to rhods-admins"
        for claim in $(sandbox_claims); do report INFO "Would create the connection to the bucket $claim if it does not exist"; done
        finish
    fi

    for item in ai-admin:RHOAI_ADMIN_PASSWORD ai-developer:RHOAI_DEVELOPER_PASSWORD; do
        name=${item%%:*} variable=${item#*:}
        # shellcheck disable=SC2016 # The pod expands it.
        found=$(keycloak 'admin get users --target-realm "$1" --query username="$2" --query exact=true --fields username' "$REALM" "$name" </dev/null | jq -r 'length') ||
            stop FAIL "The administrator of Keycloak could not sign in or read its users" "Run: oc get pods,services -n keycloak. If RHDP disabled the account, create the users in the Keycloak console."
        if ((found)); then report PASS "The user $name exists and stays unchanged"; continue; fi
        password=$(read_setting "$variable")
        [[ -n $password ]] || { report PENDING "The user $name does not exist, and .env has no $variable" "Set it as described in env.example, then rerun."; continue; }
        guard
        # shellcheck disable=SC2016
        printf '%s' "$password" | jq -Rsc --arg name "$name" '{username: $name, enabled: true, emailVerified: true, email: "\($name)@example.com",
                firstName: "AI", lastName: ($name | sub("ai-"; "")), credentials: [{type: "password", value: ., temporary: false}]}' |
            keycloak 'admin create users --target-realm "$1" --file -' "$REALM" >/dev/null ||
            stop FAIL "The user $name could not be created" "Check the password policy of the realm, then rerun."
        report PASS "Created the user $name"
    done

    # OpenShift AI creates this group and gives its members the administrator pages.
    members=$(read_resource Group.v1.user.openshift.io rhods-admins | jq -r 'if . == null then "absent" else (.users // [] | join(" ")) end') || stop FAIL "The group rhods-admins could not be read" "Resolve access, then rerun."
    if [[ $members == absent ]]; then report PENDING "The group rhods-admins does not exist" "OpenShift AI creates it. Run: ./deployment/deploy.sh validate --component platform-rhoai-core"
    elif [[ " $members " == *" ai-admin "* ]]; then report PASS "ai-admin is an OpenShift AI administrator"
    else
        guard
        oc --request-timeout=15s adm groups add-users rhods-admins ai-admin >/dev/null 2>"$work/error" || stop FAIL "ai-admin could not be added to rhods-admins" "Check permissions, then rerun."
        report PASS "Made ai-admin an OpenShift AI administrator"
    fi
    claims=$(sandbox_claims) || stop FAIL "The buckets of demo-sandbox in Git could not be read" "Run: ./deployment/commands/check-components.sh"
    for claim in $claims; do connect_sandbox "$claim"; done
    finish
}

# check_access: for each line "<user>|<groups>|<verb>|<API group>/<resource>|<name or nothing>|<namespace>|<yes or no>|<finding>", ask OpenShift with a
# SubjectAccessReview. It judges by every role and binding and stores nothing. This is no sign-in, and it does not show who really is in a group.
check_access() {
    local user groups verb resource name namespace want text answer
    while IFS='|' read -r user groups verb resource name namespace want text; do
        answer=$(jq -nc --arg user "$user" --arg groups "$groups" --arg verb "$verb" --arg resource "$resource" --arg name "$name" --arg namespace "$namespace" '
            {apiVersion: "authorization.k8s.io/v1", kind: "SubjectAccessReview", spec: {user: $user, groups: ($groups + " system:authenticated" | split(" ")),
                resourceAttributes: {verb: $verb, group: ($resource | split("/")[0]), resource: ($resource | split("/")[1:] | join("/")), name: $name, namespace: $namespace}}}' |
            oc --request-timeout=15s create -f - -o json 2>"$work/error" |
            jq -r '.status | if (.evaluationError // "") != "" then "" elif .allowed then "yes" else "no" end') || answer=""
        if [[ -z $answer ]]; then report PENDING "The permissions of $user could not be read" "Resolve access, then rerun."
        elif [[ $answer == "$want" ]]; then report PASS "OpenShift confirms: $user $text"
        else report FAIL "Expected, but not true: $user $text" "Inspect: oc adm policy who-can $verb ${resource#*/} ${name:+$name }${namespace:+-n $namespace}"; fi
    done
}

# The boundaries of each demo user, and one permission each that shows the group works. Roles in Git cannot prove them, because other bindings count too.
# What the users can see is part of the walkthroughs. Does not sign in.
validate_platform_access() {
    members=$(read_resource Group.v1.user.openshift.io rhods-admins | jq -r '.users // [] | join(" ")') || members=""
    if [[ " $members " == *" ai-admin "* ]]; then report PASS "ai-admin is an OpenShift AI administrator"; else
        report PENDING "ai-admin is not in the group rhods-admins" "Deploy its stage again."; fi
    check_access <<'LIST'
ai-admin|rhods-admins system:authenticated:oauth|create|apps/deployments||private-models|yes|can manage private models
ai-admin|rhods-admins system:authenticated:oauth|patch|operators.coreos.com/installplans||redhat-ods-operator|no|cannot approve Operator builds
ai-admin|rhods-admins system:authenticated:oauth|patch|operators.coreos.com/subscriptions||redhat-ods-operator|no|cannot change which builds Git selects
ai-admin|rhods-admins system:authenticated:oauth|patch|argoproj.io/applications||openshift-gitops|no|cannot change the Applications
ai-admin|rhods-admins system:authenticated:oauth|get|/secrets|||no|cannot read secrets across the cluster
ai-admin|rhods-admins system:authenticated:oauth|get|/secrets||redhat-ods-monitoring|no|cannot read secrets of the monitoring stack
ai-developer|ai-developers system:authenticated:oauth|create|apps/deployments||demo-sandbox|yes|can work in demo-sandbox
ai-developer|ai-developers system:authenticated:oauth|get|monitoring.coreos.com/prometheuses/api|k8s|openshift-monitoring|no|cannot read the metrics of the cluster
ai-developer|ai-developers system:authenticated:oauth|get|serving.kserve.io/llminferenceservices|qwen3-8-27b|private-models|no|cannot read or call the model qwen3-8-27b
ai-developer|ai-developers system:authenticated:oauth|create|trustyai.opendatahub.io/evaluations||model-evaluation|no|cannot start evaluations
ai-developer|ai-developers system:authenticated:oauth|get|/secrets||private-models|no|cannot read secrets of private models
LIST
    local claims claim connection state
    claims=$(sandbox_claims) || stop FAIL "The buckets of demo-sandbox in Git could not be read" "Run: ./deployment/commands/check-components.sh"
    for claim in $claims; do
        connection=$(sandbox_connection "$claim") && [[ -n $connection ]] && state=$(connection_state "$claim") || state=unknown
        case "$state" in
            current) report PASS "demo-sandbox has the bucket $claim and a connection to it" ;;
            different) report PENDING "The connection to the bucket $claim does not match its credentials or address" \
                "Review who changed it. Nothing overwrites it. See Operations in gitops/platform/cluster-configs/users-and-projects/README.md." ;;
            absent) report PENDING "demo-sandbox has no connection to the bucket $claim" "Deploy its stage again." ;;
            *) report PENDING "The bucket $claim is not ready or could not be read" "Inspect: oc describe objectbucketclaim $claim -n demo-sandbox" ;;
        esac
    done
    report INFO "Nobody signed in. The README of platform-access describes the sign-in of both users"
    finish
}

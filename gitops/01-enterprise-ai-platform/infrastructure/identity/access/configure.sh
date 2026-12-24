#!/usr/bin/env bash
# Create the demo users ai-admin and ai-developer in the Keycloak that RHDP provides. Normally called by the shared deploy.sh.
# Usage: configure.sh [--plan]
# Reads DEMO_AI_ADMIN_PASSWORD and DEMO_AI_DEVELOPER_PASSWORD from .env, and only for a user that does not exist yet.
# Side effects: creates the missing users and adds ai-admin to the OpenShift group rhods-admins. Never changes an existing user, a password,
#   the realm, the OAuth configuration or the RHDP administrator. Users are not manifests, because Git holds no credentials.
# Exit codes: 0 done, 1 failed, 2 pending.
set -euo pipefail
# shellcheck source=../../../../../deployment/scripts/components.sh
source "$(dirname "${BASH_SOURCE[0]}")/../../../../../deployment/scripts/components.sh"
guard
REALM=sso

# keycloak <script> [<argument>...]: run a script in the Keycloak pod, signed in as its bootstrap administrator. The pod already holds those
# credentials, so they never leave it. The session file is removed at the end.
keycloak() {
    local script=$1
    shift
    oc --request-timeout=60s exec -i -n keycloak statefulset/keycloak -- bash -c '
        set -euo pipefail
        config=$(mktemp); trap "rm -f $config" EXIT
        admin() { /opt/keycloak/bin/kcadm.sh "$@" --config "$config"; }
        KC_CLI_PASSWORD=$KC_BOOTSTRAP_ADMIN_PASSWORD admin config credentials --server http://localhost:8080 --realm master \
            --user "$KC_BOOTSTRAP_ADMIN_USERNAME" >/dev/null 2>&1
        '"$script" keycloak "$@" 2>"$work/error"
}
# read_password <name>: a literal value from .env, never printed.
read_password() { sed -n "s/^$1=//p" "$root/.env" | tail -1; }

if [[ $(read_resource StatefulSet.v1.apps keycloak keycloak) == null ]]; then
    stop FAIL "This cluster has no Keycloak from RHDP" "Decide with the owner how demo users sign in."
fi
if [[ ${1:-} == --plan ]]; then
    report INFO "Would create ai-admin and ai-developer in Keycloak if they do not exist, and add ai-admin to rhods-admins"
    finish
fi

for item in ai-admin:DEMO_AI_ADMIN_PASSWORD ai-developer:DEMO_AI_DEVELOPER_PASSWORD; do
    name=${item%%:*} variable=${item#*:}
    # shellcheck disable=SC2016 # The pod expands it.
    found=$(keycloak 'admin get users --target-realm "$1" --query username="$2" --query exact=true --fields username' "$REALM" "$name" </dev/null | jq -r 'length') ||
        stop FAIL "Keycloak did not accept its bootstrap administrator" "Check whether RHDP disabled that account. Create the users in the Keycloak console instead."
    if ((found)); then report PASS "The user $name exists and stays unchanged"; continue; fi
    password=$(read_password "$variable")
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
if [[ $members == absent ]]; then report PENDING "The group rhods-admins does not exist" "OpenShift AI creates it. Run validate.sh --component platform-rhoai-core."
elif [[ " $members " == *" ai-admin "* ]]; then report PASS "ai-admin is an OpenShift AI administrator"
else
    guard
    oc --request-timeout=15s adm groups add-users rhods-admins ai-admin >/dev/null 2>"$work/error" || stop FAIL "ai-admin could not be added to rhods-admins" "Check permissions, then rerun."
    report PASS "Made ai-admin an OpenShift AI administrator"
fi
finish

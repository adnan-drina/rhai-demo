#!/usr/bin/env bash
# The credentials, the object storage and the public address of GitLab, and its sign-in through Keycloak.
# Source it. A step carries the ID of its component, and commands/step.sh runs it. The README of the component says why it is needed.

# ---- GitLab's own API, for what lives inside GitLab and not in OpenShift. Only configure steps use it. ----
# ai_appdev_gitlab_open: set $gitlab, the public address, and write the header with a new administrator token to the protected file $work/gitlab.
# GitLab creates the token inside its own pod, which takes about a minute. An interruption in that minute can leave a token whose value nobody received.
ai_appdev_gitlab_open() {
    gitlab=https://$(ai_appdev_route_host gitlab gitlab-system) || stop PENDING "GitLab has no public address" "Run: ./deployment/deploy.sh validate ai-appdev/workspaces"
    guard
    trap ai_appdev_gitlab_close EXIT
    trap 'exit 1' HUP
    oc --request-timeout=300s exec -n gitlab-system deployment/gitlab-toolbox -c toolbox -- gitlab-rails runner \
        "puts User.find_by_username!('root').personal_access_tokens.create!(name: 'rhai-demo', scopes: ['api'], expires_at: 1.day.from_now).token" 2>"$work/error" |
        tail -1 | sed 's/^/PRIVATE-TOKEN: /' >"$work/gitlab" && grep -qE '^PRIVATE-TOKEN: [^ ]{20,}$' "$work/gitlab" ||
        stop PENDING "GitLab gave no access to its administration" "Inspect: oc get pods -n gitlab-system. Rerun when the toolbox runs."
}
# ai_appdev_gitlab_close: every exit of the step comes through here, also after a failure and Ctrl+C. It revokes the token, then the usual cleanup follows.
ai_appdev_gitlab_close() {
    local status=$?
    set +e
    trap '' INT TERM HUP
    if grep -qE '^PRIVATE-TOKEN: [^ ]{20,}$' "$work/gitlab" 2>/dev/null && [[ $(ai_appdev_gitlab_call DELETE /personal_access_tokens/self) != 204 ]]; then
        report INFO "The temporary administrator token could not be revoked. It ends within a day" "Revoke the token rhai-demo of the account root in GitLab under Admin > Users."
    fi
    (exit "$status")
    cleanup
}
# ai_appdev_gitlab_call <method> <path>: write the answer to $work/answer and print the status code. POST and PUT read their JSON from standard input.
ai_appdev_gitlab_call() {
    local args=()
    [[ $1 == GET || $1 == DELETE ]] || args=(--header "Content-Type: application/json" --data @-)
    curl --silent --max-time 60 --output "$work/answer" --write-out '%{http_code}' --header "@$work/gitlab" --request "$1" ${args[@]+"${args[@]}"} "$gitlab/api/v4$2" || echo " none"
}
# ai_appdev_gitlab_ensure <what> <path that shows it> <path that creates it>: leave it alone if it exists. Otherwise create it from the JSON on standard input.
# Afterwards $work/answer describes it.
ai_appdev_gitlab_ensure() {
    local code body
    body=$(cat)
    code=$(ai_appdev_gitlab_call GET "$2")
    [[ $code != 200 ]] || return 0
    [[ $code == 404 ]] || stop FAIL "GitLab could not tell whether $1 exists (status $code)" "Inspect: oc get pods -n gitlab-system"
    code=$(printf '%s' "$body" | ai_appdev_gitlab_call POST "$3")
    [[ $code == 201 ]] || stop FAIL "GitLab did not create $1 (status $code)" "Inspect: oc logs deployment/gitlab-webservice-default -n gitlab-system -c webservice"
    report PASS "Created $1 in GitLab"
}

# Give GitLab what Git cannot hold: the credentials of its database, its storage connection, its public address and its client in Keycloak.
# Side effects: creates the Secrets gitlab-database, gitlab-object-storage and gitlab-oidc if they do not exist, and the Keycloak client gitlab through
#   the Platform’s keycloak_client. Writes the host of the Route into the GitLab resource of this component. Never changes an existing Secret.
#   Applies console-link.yaml with the address, unless somebody else manages that link.
configure_ai_appdev_gitlab() {
    local host callback
    ensure_database gitlab-system gitlab-database gitlab "${1:-}"
    if [[ ${1:-} == --plan ]]; then
        report INFO "Would create the Secrets gitlab-object-storage and gitlab-oidc and the Keycloak client gitlab if they do not exist"
        report INFO "Would write the host of the Route into the GitLab resource and set the menu link to GitLab"
        finish
    fi

    if ! ai_appdev_has_secret gitlab-object-storage gitlab-system; then
        bucket_ready() { exists ConfigMap gitlab-uploads gitlab-system && exists Secret gitlab-uploads gitlab-system; }
        wait_for bucket_ready || stop PENDING "The bucket gitlab-uploads is not ready" "Inspect: oc describe objectbucketclaim gitlab-uploads -n gitlab-system"
        # GitLab wants in one value what the claim generates in several.
        { read_resource ConfigMap gitlab-uploads gitlab-system && read_resource Secret gitlab-uploads gitlab-system; } |
            jq -sc '.[0].data as $bucket | (.[1].data | map_values(@base64d)) as $keys | {connection: ({provider: "AWS", region: "us-east-1", path_style: true,
                endpoint: "https://\($bucket.BUCKET_HOST):\($bucket.BUCKET_PORT)", aws_access_key_id: $keys.AWS_ACCESS_KEY_ID, aws_secret_access_key: $keys.AWS_SECRET_ACCESS_KEY} | tojson)}' |
            ai_appdev_create_secret gitlab-object-storage gitlab-system || stop FAIL "The Secret gitlab-object-storage could not be created" "Check permissions on gitlab-system, then rerun."
    fi

    route_ready() { host=$(ai_appdev_route_host gitlab gitlab-system); }
    wait_for route_ready || stop PENDING "OpenShift has not assigned an address to GitLab" "Inspect: oc describe route gitlab -n gitlab-system"
    guard
    oc --request-timeout=15s patch gitlabs.apps.gitlab.com gitlab -n gitlab-system --type=merge \
        -p "$(jq -nc --arg host "$host" '{spec: {chart: {values: {global: {hosts: {gitlab: {name: $host}}}}}}}')" >/dev/null 2>"$work/error" ||
        stop FAIL "The address could not be written into the GitLab resource" "Check permissions, then rerun."
    report PASS "GitLab uses the address of its Route"

    if ! ai_appdev_has_secret gitlab-oidc gitlab-system; then
        callback=https://$host/users/auth/openid_connect/callback
        # The Platform’s function creates the client if it is missing and prints {issuer, secret}. GitLab reserves usernames that start with “ai-”,
        # so it makes them from the full name: “AI developer” becomes AIdeveloper.
        keycloak_client gitlab "$callback" | jq -c --arg callback "$callback" '{provider: ({name: "openid_connect", label: "OpenShift login",
            args: {name: "openid_connect", scope: ["openid", "profile", "email"], response_type: "code", issuer, discovery: true, client_auth_method: "basic", uid_field: "sub",
                gitlab_username_claim: "name", pkce: true, client_options: {identifier: "gitlab", secret, redirect_uri: $callback}}} | tojson)}' |
            ai_appdev_create_secret gitlab-oidc gitlab-system || stop FAIL "The Secret gitlab-oidc could not be created" "Check permissions on gitlab-system and any finding above, then rerun."
    fi
    ai_appdev_menu_link gitlab "$host" -/pwa-icons/logo-192.png
    finish
}

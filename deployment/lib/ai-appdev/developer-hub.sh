#!/usr/bin/env bash
# The addresses and credentials of Developer Hub, and its sign-in through Keycloak.
# Source it. A step carries the ID of its component, and commands/step.sh runs it. The README of the component says why it is needed.

# Give Developer Hub what Git cannot hold: its own address, those of GitLab and Argo CD, a key for its sessions, its client in Keycloak and its account in Argo CD.
# Side effects: creates the Secret developer-hub if it does not exist, and the Keycloak client developer-hub through the Platform’s keycloak_client.
#   Applies console-link.yaml with the address, unless somebody else manages that link.
configure_ai_appdev_developer_hub() {
    local host gitlab argocd
    if [[ ${1:-} == --plan ]]; then
        report INFO "Would create the Secret developer-hub and the Keycloak client developer-hub if they do not exist, and set the menu link to Developer Hub"
        finish
    fi
    address_known() { host=$(ai_appdev_route_host developer-hub rhdh); }
    wait_for address_known || stop PENDING "Developer Hub has no public address" "Inspect: oc get route developer-hub -n rhdh"
    if ! ai_appdev_has_secret developer-hub rhdh; then
        exists Secret developer-hub-local-user "$INSTANCE_NS" || stop PENDING "Argo CD has no account for Developer Hub" "Run: ./deployment/deploy.sh bootstrap. Then rerun."
        others_known() { gitlab=$(ai_appdev_route_host gitlab gitlab-system) && argocd=$(ai_appdev_route_host openshift-gitops-server "$INSTANCE_NS"); }
        wait_for others_known || stop PENDING "GitLab or Argo CD has no public address" "Inspect: oc get routes -A"
        # In this order: {issuer, secret} of the client, which the Platform’s function creates if it is missing, a new key, and the token that the Operator of Argo CD keeps.
        { keycloak_client developer-hub "https://$host/api/auth/oidc/handler/frame" && openssl rand -hex 32 | jq -R . &&
            read_resource Secret developer-hub-local-user "$INSTANCE_NS" | jq '.data.apiToken // "" | @base64d'; } |
            jq -sc --arg url "https://$host" --arg gitlab "$gitlab" --arg argocd "https://$argocd" '{BASE_URL: $url, GITLAB_HOST: $gitlab, SESSION_SECRET: .[1],
                KEYCLOAK_ISSUER: .[0].issuer, KEYCLOAK_CLIENT_SECRET: .[0].secret, ARGOCD_URL: $argocd, ARGOCD_TOKEN: .[2]}' |
            ai_appdev_create_secret developer-hub rhdh || stop FAIL "The Secret developer-hub could not be created" "Check permissions on rhdh and any finding above, then rerun."
    fi
    ai_appdev_menu_link developer-hub "$host" favicon.svg
    finish
}

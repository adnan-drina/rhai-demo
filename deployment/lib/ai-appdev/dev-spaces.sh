#!/usr/bin/env bash
# The login of Dev Spaces at GitLab.
# Source it. A step carries the ID of its component, and commands/step.sh runs it. The README of the component says why it is needed.

# Register Dev Spaces as an application in GitLab, so that a workspace gets access to the repositories of the person who started it.
# Side effects: creates the application “OpenShift Dev Spaces” in GitLab and the Secret gitlab-oauth-config that Dev Spaces reads. Uses a temporary
#   administrator token of GitLab. Does nothing in a stage without this connection or if the Secret exists.
configure_ai_appdev_dev_spaces() {
    local devspaces code
    desired ai-appdev-dev-spaces | jq -e 'select(.kind == "CheCluster").spec.gitServices' >/dev/null || finish
    if [[ ${1:-} == --plan ]]; then
        report INFO "Would register Dev Spaces as an application in GitLab and create the Secret gitlab-oauth-config if it does not exist"
        finish
    fi
    ! ai_appdev_has_secret gitlab-oauth-config openshift-devspaces || finish
    address_known() { devspaces=$(read_resource CheCluster.v2.org.eclipse.che devspaces openshift-devspaces | jq -r '.status.cheURL // ""') && [[ -n $devspaces ]]; }
    wait_for address_known || stop PENDING "Dev Spaces has no public address" "Inspect: oc describe checluster devspaces -n openshift-devspaces"
    ai_appdev_gitlab_open
    # GitLab shows the secret of an application only in this answer.
    code=$(jq -nc --arg callback "${devspaces%/}/api/oauth/callback" '{name: "OpenShift Dev Spaces", redirect_uri: $callback, scopes: "api write_repository openid", confidential: true}' |
        ai_appdev_gitlab_call POST /applications)
    [[ $code == 201 ]] || stop FAIL "GitLab did not register Dev Spaces (status $code)" "Inspect: oc logs deployment/gitlab-webservice-default -n gitlab-system -c webservice"
    jq -c '{id: .application_id, secret}' "$work/answer" | ai_appdev_create_secret gitlab-oauth-config openshift-devspaces "$(jq -nc --arg gitlab "$gitlab" '{
        labels: {"app.kubernetes.io/part-of": "che.eclipse.org", "app.kubernetes.io/component": "oauth-scm-configuration"},
        annotations: {"che.eclipse.org/oauth-scm-server": "gitlab", "che.eclipse.org/scm-server-endpoint": $gitlab}}')" ||
        stop FAIL "The Secret gitlab-oauth-config could not be created" "Check permissions on openshift-devspaces, remove the application “OpenShift Dev Spaces” in GitLab, then rerun."
    finish
}

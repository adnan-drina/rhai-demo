#!/usr/bin/env bash
# The credentials of SonarQube, and the console pages of OpenShift Pipelines.
# Source it. A step carries the ID of its component, and commands/step.sh runs it. The README of the component says why it is needed.

# ai_appdev_sonarqube_login <password on standard input>: write the header for the administrator to the protected file $work/sonarqube.
ai_appdev_sonarqube_login() { jq -Rrj '"Authorization: Basic \("admin:" + . | @base64)"' >"$work/sonarqube"; }
# ai_appdev_sonarqube_call <path> [<curl option>...]: write the answer to $work/answer and print the status code. Needs $sonarqube, the forwarded address.
ai_appdev_sonarqube_call() {
    local path=$1
    shift
    curl --silent --max-time 60 --output "$work/answer" --write-out '%{http_code}' --header "@$work/sonarqube" "$@" "$sonarqube$path" || echo " none"
}
# ai_appdev_sonarqube_address: forward a local port to the Service and set $sonarqube when it is up. SonarQube has no address outside the cluster.
ai_appdev_sonarqube_address() {
    forward sonarqube service/sonarqube 9000 && sonarqube=http://127.0.0.1:$local_port || return 1
    [[ $(curl --silent --max-time 10 "$sonarqube/api/system/status" | jq -r .status 2>/dev/null) == UP ]]
}
# ai_appdev_sonarqube_open: set $sonarqube and sign in with the stored password.
ai_appdev_sonarqube_open() {
    wait_for ai_appdev_sonarqube_address || stop PENDING "SonarQube does not answer yet" "Inspect: oc get pods -n sonarqube"
    read_resource Secret sonarqube-admin sonarqube | jq -rj '.data.password // "" | @base64d' | ai_appdev_sonarqube_login
}

# Give SonarQube what Git cannot hold: the credentials of its database and a password for its administrator.
# Side effects: creates the Secrets sonarqube-database and sonarqube-admin if they do not exist and replaces the default password of the account admin.
configure_ai_appdev_sonarqube() {
    local sonarqube code
    ensure_database sonarqube sonarqube-database sonarqube "${1:-}"
    if [[ ${1:-} == --plan ]]; then report INFO "Would create the Secret sonarqube-admin and replace the default password if this has not happened"; finish; fi
    # SonarQube asks for all four kinds of characters.
    if ! ai_appdev_has_secret sonarqube-admin sonarqube; then
        openssl rand -hex 24 | jq -Rc '{user: "admin", password: "Aa1!\(.)"}' | ai_appdev_create_secret sonarqube-admin sonarqube ||
            stop FAIL "The Secret sonarqube-admin could not be created" "Check permissions on sonarqube, then rerun."
    fi
    ai_appdev_sonarqube_open
    code=$(ai_appdev_sonarqube_call /api/authentication/validate)
    [[ $code == 200 ]] || stop FAIL "SonarQube did not check its administrator password (status $code)" "Inspect: oc logs statefulset/sonarqube -n sonarqube"
    if jq -e .valid "$work/answer" >/dev/null; then report INFO "The administrator password of SonarQube stays unchanged"; finish; fi
    # Only a new installation still accepts the default password. Any other was set by a person.
    guard
    printf admin | ai_appdev_sonarqube_login
    code=$(read_resource Secret sonarqube-admin sonarqube | jq -rj '.data.password | @base64d' |
        ai_appdev_sonarqube_call /api/users/change_password --data "login=admin&previousPassword=admin" --data-urlencode password@-)
    [[ $code == 204 ]] || stop FAIL "The Secret sonarqube-admin does not hold the administrator password (status $code)" "Find out who changed it and correct the Secret. Nothing was changed."
    report PASS "Replaced the default administrator password of SonarQube"
    finish
}

# Turn on the pages for pipelines in the web console.
# Side effects: adds one entry to the console Operator’s list of enabled plugins, which several Operators share. Changes nothing on a rerun.
configure_ai_appdev_pipelines() {
    local PLUGIN=pipelines-console-plugin
    if [[ ${1:-} == --plan ]]; then
        [[ $(plugin_state) == enabled ]] || report INFO "Would enable the console plugin $PLUGIN"
    else
        enable_plugin
    fi
    finish
}
# The web console plugin, which no resource in Git reports.
validate_ai_appdev_pipelines() {
    local PLUGIN=pipelines-console-plugin
    check_plugin "the deployment of its stage"
    finish
}

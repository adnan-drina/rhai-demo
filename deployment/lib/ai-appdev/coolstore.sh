#!/usr/bin/env bash
# The sample project Coolstore: its team and repositories inside GitLab, its project in SonarQube, and what starts its pipelines.
# Source it. A step carries the ID of its component, and commands/step.sh runs it. The README of the component says why it is needed.

# The reviewed commit of the public example. The files in demos/enterprise-development/repositories/ go on top of it.
COOLSTORE_SOURCE=https://github.com/adnan-drina/coolstore-inventory-service.git
COOLSTORE_COMMIT=63ddbde69dec59ee615b49f21c2a2aefcd8cb5e1
# What runs Coolstore. Argo CD follows a repository in GitLab here, so no ApplicationSet can register it.
COOLSTORE_APPLICATION=$root/demos/enterprise-development/gitops/argocd/coolstore.yaml
# What connects its repository with OpenShift Pipelines, without the address of GitLab.
COOLSTORE_PIPELINES=$root/demos/enterprise-development/gitops/coolstore/pipelines-repository.yaml

# ai_appdev_coolstore_member <name> <role>: give a demo user an account and a role in the group. GitLab calls 30 a Developer and 40 a Maintainer.
# The first sign-in finds the account by the address, which the Platform sets in Keycloak. The username has no hyphen, because GitLab reserves “ai-”.
ai_appdev_coolstore_member() {
    local account code
    code=$(ai_appdev_gitlab_call GET "/users?username=${1/-/}")
    [[ $code == 200 ]] || stop FAIL "GitLab did not show its accounts (status $code)" "Inspect: oc get pods -n gitlab-system"
    account=$(jq -r '.[0].id // ""' "$work/answer")
    if [[ -z $account ]]; then
        guard
        code=$(jq -nc --arg name "$1" '{username: ($name | sub("-"; "")), name: $name, email: "\($name)@example.com", force_random_password: true, skip_confirmation: true}' |
            ai_appdev_gitlab_call POST /users)
        [[ $code == 201 ]] && account=$(jq -re .id "$work/answer") || stop FAIL "GitLab did not create an account for $1 (status $code)" "Look for another account with the same address in GitLab."
        report PASS "Created the account of $1 in GitLab"
    fi
    jq -nc --argjson account "$account" --argjson role "$2" '{user_id: $account, access_level: $role}' |
        ai_appdev_gitlab_ensure "the membership of $1" "/groups/coolstore/members/$account" /groups/coolstore/members
}

# ai_appdev_coolstore_repository <name> <description> [<source> <commit>]: a public project with one commit, made of the source and our files for it.
# A project that has content stays as it is, because it belongs to the team from then on.
ai_appdev_coolstore_repository() {
    local group at=$work/$1 token
    ai_appdev_gitlab_ensure "the group coolstore" /groups/coolstore /groups <<<'{"name": "Coolstore", "path": "coolstore", "visibility": "public"}'
    group=$(jq -re .id "$work/answer")
    # GitLab’s own Auto DevOps has no runner here. Its pipeline would wait forever and block every merge.
    jq -nc --argjson group "$group" --arg name "$1" --arg about "$2" '{name: $name, path: $name, namespace_id: $group, description: $about, visibility: "public",
            default_branch: "main", initialize_with_readme: false, auto_devops_enabled: false, remove_source_branch_after_merge: true}' |
        ai_appdev_gitlab_ensure "the project $1" "/projects/coolstore%2F$1" /projects
    if ! jq -e .empty_repo "$work/answer" >/dev/null; then report INFO "The repository $1 has content and stays unchanged"; return; fi

    # Git reads the token from this protected file, and nothing from the settings of the person who deploys.
    token=$(sed 's/^PRIVATE-TOKEN: //' "$work/gitlab" | tr -d '\n' | sed 's/^/rhai-demo:/' | base64 | tr -d '\n')
    printf '[user]\n\tname = Coolstore\n\temail = coolstore@example.com\n[http "%s/"]\n\textraHeader = "Authorization: Basic %s"\n' "$gitlab" "$token" >"$work/gitconfig"
    guard
    # Each command needs the one before. Bash ignores “set -e” in a group that is followed by ||, so only && keeps an incomplete copy from being pushed.
    (
        export GIT_CONFIG_GLOBAL=$work/gitconfig GIT_CONFIG_NOSYSTEM=1 GIT_TERMINAL_PROMPT=0
        git init --quiet --initial-branch=main "$at" && cd "$at" &&
            { [[ -z ${3:-} ]] || { git fetch --quiet --depth 1 "$3" "$4" && git checkout --quiet FETCH_HEAD -- .; }; } &&
            cp -R "$root/demos/enterprise-development/repositories/$1/." . &&
            git add --all && git commit --quiet --message "Start $1" &&
            git push --quiet "$gitlab/coolstore/$1.git" main
    ) >/dev/null 2>"$work/error" || stop FAIL "The repository $1 could not be filled" "Check access to GitHub and GitLab from this machine, then rerun."
    rm -f "$work/gitconfig"
    report PASS "Filled the repository $1"
}

# ai_appdev_coolstore_delivers: this stage builds Coolstore in pipelines.
ai_appdev_coolstore_delivers() { desired enterprise-development-coolstore | jq -se 'any(.[]; .kind == "Namespace" and .metadata.name == "coolstore-build")' >/dev/null; }
# ai_appdev_coolstore_token <project> <scope>: a token of the project itself, so no person's token is in a pipeline. It ends after 360 days, because GitLab allows one year.
# Afterwards $work/answer holds it. As a Maintainer it may report on, or push to, the protected branch main.
ai_appdev_coolstore_token() {
    local code
    code=$(jq -nc --arg scope "$2" '{name: "rhai-demo-pipeline", scopes: [$scope], access_level: 40, expires_at: (now + 360 * 86400 | strftime("%Y-%m-%d"))}' |
        ai_appdev_gitlab_call POST "/projects/coolstore%2F$1/access_tokens")
    [[ $code == 201 ]] && jq -e '(.token // "") != ""' "$work/answer" >/dev/null || stop FAIL "GitLab did not create a token for $1 (status $code)" "Inspect the access tokens of the project in GitLab."
}

# What stage 20-delivery adds. Secrets and the webhook are created once and then stay as they are.
ai_appdev_coolstore_delivery() {
    local app=coolstore-inventory-service path=/projects/coolstore%2Fcoolstore-inventory-service controller code hook
    ai_appdev_coolstore_repository coolstore-gitops "Describes what runs in coolstore-dev"

    # A token that can only send results for this one project.
    if ! ai_appdev_has_secret sonarqube coolstore-build; then
        ai_appdev_sonarqube_open
        code=$(ai_appdev_sonarqube_call "/api/components/show?component=$app")
        if [[ $code == 404 ]]; then code=$(ai_appdev_sonarqube_call /api/projects/create --data "project=$app&name=$app&mainBranch=main&visibility=public"); fi
        [[ $code == 200 ]] || stop FAIL "SonarQube has no project for Coolstore (status $code)" "Inspect: oc logs statefulset/sonarqube -n sonarqube"
        # A token left by an interrupted run has a value that nobody knows.
        [[ $(ai_appdev_sonarqube_call /api/user_tokens/revoke --data name=coolstore-pipeline) == 204 ]] &&
            [[ $(ai_appdev_sonarqube_call /api/user_tokens/generate --data "name=coolstore-pipeline&type=PROJECT_ANALYSIS_TOKEN&projectKey=$app") == 200 ]] ||
            stop FAIL "SonarQube did not create a token for Coolstore" "Inspect: oc logs statefulset/sonarqube -n sonarqube"
        jq -c '{token}' "$work/answer" | ai_appdev_create_secret sonarqube coolstore-build ||
            stop FAIL "The Secret sonarqube could not be created" "Check permissions on coolstore-build, then rerun."
        rm -f "$work/sonarqube" "$work/answer"
    fi

    if ! ai_appdev_has_secret gitlab-webhook coolstore-build; then
        ai_appdev_coolstore_token "$app" api
        { cat "$work/answer"; openssl rand -hex 20 | jq -R .; } | jq -sc '{"provider.token": .[0].token, "webhook.secret": .[1]}' | ai_appdev_create_secret gitlab-webhook coolstore-build ||
            stop FAIL "The Secret gitlab-webhook could not be created" "Check permissions on coolstore-build, revoke the new access token of $app in GitLab, then rerun."
    fi
    if ! ai_appdev_has_secret coolstore-gitops coolstore-build; then
        ai_appdev_coolstore_token coolstore-gitops write_repository
        jq -c --arg host "${gitlab#https://}" '{".git-credentials": "https://rhai-demo:\(.token)@\($host)\n", ".gitconfig": "[credential]\n\thelper = store\n"}' "$work/answer" |
            ai_appdev_create_secret coolstore-gitops coolstore-build ||
            stop FAIL "The Secret coolstore-gitops could not be created" "Check permissions on coolstore-build, revoke the new access token of coolstore-gitops in GitLab, then rerun."
    fi

    # OpenShift Pipelines finds the project by the public address that GitLab sends with every event.
    oc patch --local --filename "$COOLSTORE_PIPELINES" --type=merge --output=yaml --patch "$(jq -nc --arg gitlab "$gitlab" --arg app "$app" \
        '{spec: {url: "\($gitlab)/coolstore/\($app)", git_provider: {url: $gitlab}}}')" >"$work/repository" 2>"$work/error" ||
        stop FAIL "The Repository of $app could not be prepared" "Inspect: ${COOLSTORE_PIPELINES#"$root/"}"
    apply "$work/repository" Repository
    report PASS "OpenShift Pipelines knows $app"

    # Until the first pipeline has written an image, the application cannot start.
    apply "$COOLSTORE_APPLICATION" Application
    report PASS "Argo CD follows coolstore-gitops"

    # In every run and before the webhook, so that no earlier or interrupted run can leave it out.
    code=$(ai_appdev_gitlab_call PUT "$path" <<<'{"only_allow_merge_if_pipeline_succeeds": true}')
    [[ $code == 200 ]] || stop FAIL "GitLab did not make the checks mandatory for Coolstore (status $code)" "Rerun the same command."
    report PASS "Merging in Coolstore needs a successful pipeline"

    controller=$(ai_appdev_route_host pipelines-as-code-controller openshift-pipelines) ||
        stop PENDING "OpenShift Pipelines has no address for GitLab" "Inspect: oc get route pipelines-as-code-controller -n openshift-pipelines"
    code=$(ai_appdev_gitlab_call GET "$path/hooks")
    [[ $code == 200 ]] || stop FAIL "GitLab did not show the webhooks of Coolstore (status $code)" "Inspect: oc get pods -n gitlab-system"
    if jq -e --arg url "https://$controller" 'any(.[]; .url == $url)' "$work/answer" >/dev/null; then report INFO "The webhook of Coolstore exists and stays unchanged"; return; fi
    code=$(read_resource Secret gitlab-webhook coolstore-build | jq -c --arg url "https://$controller" '{$url, token: (.data["webhook.secret"] | @base64d),
        push_events: true, merge_requests_events: true, note_events: true, enable_ssl_verification: true}' | ai_appdev_gitlab_call POST "$path/hooks")
    [[ $code == 201 ]] && hook=$(jq -re .id "$work/answer") || stop FAIL "GitLab did not create the webhook of Coolstore (status $code)" "Rerun the same command."
    report PASS "GitLab tells OpenShift Pipelines about every change of Coolstore"
    # Once, with the new webhook: GitLab's own test sends the last push again. The first pipeline builds the image and gives SonarQube the state that later
    # changes are compared with. The validation that follows waits for the result, and the README says how to repeat it by hand.
    code=$(ai_appdev_gitlab_call POST "$path/hooks/$hook/test/push_events" <<<'{}')
    if [[ $code == 201 ]]; then report PASS "Started the first pipeline of Coolstore"; else report INFO "GitLab could not start the first pipeline (status $code)"; fi
}

# The AppProject belongs to the Platform. Without it, Argo CD would refuse the Application after everything else exists.
preflight_enterprise_development_coolstore() {
    ! ai_appdev_coolstore_delivers || exists AppProject.v1alpha1.argoproj.io coolstore "$INSTANCE_NS" ||
        report PENDING "Argo CD has no project for Coolstore" "Run: ./deployment/deploy.sh bootstrap. Then rerun."
    finish
}

# Create the team and the repository of Coolstore in GitLab. Neither is an OpenShift resource, so Git cannot declare them for Argo CD.
# Side effects: creates the accounts ai-admin and ai-developer, the group coolstore and its project in GitLab, if they do not exist. Uses a temporary
#   administrator token of GitLab. Never changes a repository that has content. Stage 20-delivery also creates the project coolstore-gitops, a project
#   in SonarQube, three Secrets and a Repository in coolstore-build, the Application coolstore in Argo CD and a webhook in GitLab, and starts the first pipeline.
configure_enterprise_development_coolstore() {
    if [[ ${1:-} == --plan ]]; then
        report INFO "Would create the group coolstore in GitLab, with ai-admin and ai-developer, and its project if they do not exist"
        ! ai_appdev_coolstore_delivers || report INFO "Would connect the project with SonarQube and OpenShift Pipelines, make a successful pipeline mandatory, let Argo CD follow coolstore-gitops and start the first pipeline"
        finish
    fi
    ai_appdev_gitlab_open
    ai_appdev_coolstore_repository coolstore-inventory-service "Tells the shop what is in stock" "$COOLSTORE_SOURCE" "$COOLSTORE_COMMIT"
    ai_appdev_coolstore_member ai-admin 40
    ai_appdev_coolstore_member ai-developer 30
    ! ai_appdev_coolstore_delivers || ai_appdev_coolstore_delivery
    finish
}

# The result of the whole delivery, for the commit that is on main now. The pipeline of main waits for the quality gate before it builds, so its success
# covers the tests, the gate and the image. Read-only: it starts no pipeline, and GitLab shows a public project without a credential.
validate_enterprise_development_coolstore() {
    local host commit run state again="Repeat it in GitLab: Settings > Webhooks > Test > Push events. Inspect: oc get pipelinerun -n coolstore-build"
    ai_appdev_coolstore_delivers || finish
    host=$(ai_appdev_route_host gitlab gitlab-system) &&
        commit=$(GIT_CONFIG_GLOBAL=/dev/null GIT_TERMINAL_PROMPT=0 git ls-remote "https://$host/coolstore/coolstore-inventory-service.git" refs/heads/main 2>"$work/error" | cut -f1) &&
        [[ -n $commit ]] || stop PENDING "GitLab did not show the commit on main of Coolstore" "Inspect: oc get pods -n gitlab-system"
    # OpenShift Pipelines labels every run with its commit and with the name of its file in .tekton/. A repeated run counts instead of the one before.
    run=$(read_list PipelineRun.v1.tekton.dev coolstore-build | jq -r --arg commit "$commit" '[.items[] | select(.metadata.labels as $l
        | $l["pipelinesascode.tekton.dev/sha"] == $commit and $l["pipelinesascode.tekton.dev/original-prname"] == "main")] | sort_by(.metadata.creationTimestamp) | last
        | if . == null then "absent" else first(.status.conditions[]? | select(.type == "Succeeded") | .status) // "Unknown" end') || run=unreadable
    case "$run" in
        True) report PASS "The pipeline of main succeeded for commit ${commit:0:12}, with its tests and the quality gate" ;;
        False) report FAIL "The pipeline of main failed for commit ${commit:0:12}" "Correct the cause that its log shows. $again" ;;
        Unknown) report PENDING "The pipeline of main still runs for commit ${commit:0:12}" "It takes a few minutes." ;;
        *) report PENDING "No pipeline of main is known for commit ${commit:0:12} ($run)" "$again" ;;
    esac
    # No ApplicationSet owns this Application, so the shared checks do not see it.
    state=$(live_application coolstore | jq -r 'if . == null then "absent" else "\(.status.sync.status // "Unknown") and \(.status.health.status // "Unknown")" end') || state=unknown
    if [[ $state == "Synced and Healthy" ]]; then report PASS "Argo CD runs what coolstore-gitops describes"; else
        report PENDING "The Application coolstore is $state" "It starts after the first pipeline. Inspect: oc describe applications.argoproj.io coolstore -n $INSTANCE_NS"; fi
    finish
}

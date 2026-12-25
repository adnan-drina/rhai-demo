#!/usr/bin/env bash
# Deploy, check and operate the demo. This is the only command that people run. It finds what a name means and passes the work on to commands/.
# Usage: ./deployment/deploy.sh help
# Exit codes: 0 done, 1 failed or refused, 2 waiting for a person or for a rerun.
set -euo pipefail
# shellcheck source=lib/gitops.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib/gitops.sh"

help() {
    cat <<'TEXT'
Usage: ./deployment/deploy.sh <command> [<target>] [<options>]

Read-only
  preflight                     Is this environment suitable?
  status                        What is deployed, and at which stage?
  plan <target>                 What would a deployment change?
  validate <target>             Is everything ready?
  gpu status                    Is GPU capacity running?

These change the cluster
  bootstrap                     Install OpenShift GitOps
  apply <target>                Deploy every stage up to the target, one after the other, and show whether it is ready
  test <target>                 Run the functional tests. They write test data and remove it.
  gpu pause                     Stop the private models and remove the GPU machine
  gpu resume --zone <zone> --accept-cost
                                Start one GPU machine, which AWS bills until you pause it

Targets
TEXT
    echo "  platform                      The complete Enterprise AI Platform with governed model inference"
    each_stage | while IFS= read -r at; do echo "  $(module_of "$at")/$(stage_of "$at")"; done
    for at in models-as-a-service "$root"/gitops/solutions/*/; do at=${at%/}; ! planned "${at##*/}" || echo "  ${at##*/} · planned, nothing to deploy yet"; done
    cat <<'TEXT'
  Leave out what comes before the slash, or the number, or both: openshift-ai-foundation. A solution alone means its last stage.
  bootstrap                     With plan, validate and test: OpenShift GitOps itself
  --stage <stage>               With apply: only this stage, for a controlled rollout or recovery
  --component <ID>              With validate and test: only this component, for example platform-mlflow. Repeat it for more.

Options
  --approve-install-plan <build>  bootstrap, apply: approve the installation of exactly this Operator build. Repeat it for more.
  --take-over <name>              apply: manage this existing resource or Application from Git. Repeat it for more.
  --revision <release or SHA>     plan, apply, validate, test: use this release, or an approved temporary pin, instead of main
  --test                          apply: also run the functional tests. A next profile and every solution start only after those of what they build on.
  --deployed                      validate: accept paused GPU capacity
  --remove                        test bootstrap: remove its test Application

Exit codes: 0 done, 1 failed or refused, 2 waiting for a person or for a rerun
TEXT
}
refuse() { echo "$1 See: ./deployment/deploy.sh help" >&2; exit 1; }
run() { local name=$1; shift; exec "$BASH" "$root/deployment/commands/$name.sh" "$@"; }

# ---- Names. The stages in Git are the only list of what can be deployed. ----
each_stage() {
    local at
    for at in "$root"/gitops/{platform,solutions/*}/argocd/overlays/*/ "$root"/demos/*/gitops/argocd/overlays/*/; do [[ ! -d $at ]] || echo "${at%/}"; done
}
# planned <name>: a profile or solution of the approved architecture that Git does not deploy yet.
planned() {
    [[ $1 == models-as-a-service || -f $root/gitops/solutions/$1/README.md ]] || return 1
    ! each_stage | grep -E "/solutions/$1/argocd/|/[0-9]+-$1\$" >/dev/null
}
stage_of() { echo "${1##*/}"; }
module_of() { local at=${1%/argocd/overlays/*}; at=${at%/gitops}; echo "${at##*/}"; }
# find_stage <name>: set $stage to its directory.
find_stage() {
    local at name module last="" found=""
    stage=""
    while IFS= read -r at; do
        name=$(stage_of "$at") module=$(module_of "$at")
        case "$1" in
            "$name" | "${name#[0-9][0-9]-}" | "$module/$name" | "$module/${name#[0-9][0-9]-}") stage=$at found="$found $module/$name" ;;
            "$module") [[ -n $only ]] || last=$at ;;
        esac
    done < <(each_stage)
    [[ $found != *" "*" "* ]] || refuse "$1 is ambiguous:$found."
    stage=${stage:-$last}
    [[ -n $stage ]] || ! planned "$1" || refuse "$1 is planned. Git has nothing to deploy for it yet."
    [[ -n $stage ]] || refuse "${only:+--stage needs the name of a stage. }Nothing in Git deploys $1."
}

# ---- Commands ----
command=${1:-help}
shift $(($# > 0 ? 1 : 0))
case "$command" in
    help | -h | --help) help; exit 0 ;;
    status | gpu) run "$command" "$@" ;;
    preflight | bootstrap)
        # There is one environment so far, so nobody has to name it.
        environments=("$root"/deployment/environments/*/)
        if [[ " $* " != *" --environment "* ]]; then
            ((${#environments[@]} == 1)) || refuse "Name the environment with --environment."
            environment=${environments[0]%/}
            set -- --environment "${environment##*/}" "$@"
        fi
        run "$command" "$@" ;;
    plan | apply | validate | test) ;;
    *) refuse "Unknown command: $command." ;;
esac

target="" only="" component="" options=()
while (($#)); do
    case "$1" in
        --stage | --component | --approve-install-plan | --take-over | --revision)
            [[ -n ${2:-} && ${2:-} != -* ]] || refuse "$1 needs a value."
            case "$1" in
                --stage) [[ -z $target ]] || refuse "Name one target."; target=$2 only=true ;;
                --component) component=true; options+=("$1" "$2") ;;
                *) options+=("$1" "$2") ;;
            esac
            shift 2 ;;
        --plan) refuse "Use: ./deployment/deploy.sh plan <target>." ;;
        --continued | --tested | --through) refuse "$1 is not an option." ;; # Only a running deployment knows what it has already shown.
        -*) options+=("$1"); shift ;;
        *) [[ -z $target ]] || refuse "Name one target."; target=$1; shift ;;
    esac
done
set -- ${options[@]+"${options[@]}"}
if [[ -n $component ]]; then
    [[ $command == validate || $command == test ]] || refuse "A component is deployed with its stage."
    [[ -z $target ]] || refuse "Name a target or components, not both."
    run validate "$command" "$@"
fi
[[ -n $target ]] || refuse "Name a target."
if [[ $target == bootstrap ]]; then
    case "$command" in
        plan) exec "$BASH" "${BASH_SOURCE[0]}" bootstrap --plan "$@" ;;
        validate) run validate-bootstrap "$@" ;;
        test) run step test bootstrap "$@" ;;
        *) refuse "Use the command bootstrap." ;;
    esac
fi
find_stage "$target"
# The name of the Platform stands for all of it, so what Git cannot deploy yet keeps the result open. A stage or a profile has its own name.
if [[ $target == platform ]]; then
    missing=$(missing_from_platform)
    if [[ -n $missing ]]; then
        code=0
        "$BASH" "${BASH_SOURCE[0]}" "$command" "platform/$(stage_of "$stage")" "$@" || code=$?
        [[ $command == plan ]] && state=INFO || state=PENDING
        printf '\nEnterprise AI Platform\n  %-8s %s\n  %-8s %s\n' "$state" "The Platform is incomplete. Git does not deploy these parts yet: $missing" \
            "" "Governed model inference needs them. The result above covers ${stage##*/}. See gitops/platform/ARCHITECTURE.md"
        [[ $command == plan ]] || ((code)) || code=2
        exit "$code"
    fi
fi
case "$command" in
    plan) run apply "$stage" --plan "$@" ;;
    apply) if [[ -n $only ]]; then run apply "$stage" "$@"; else run apply-stages "$stage" "$@"; fi ;;
    *) run validate "$command" "$stage" "$@" ;;
esac

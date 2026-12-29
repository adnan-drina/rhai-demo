#!/usr/bin/env bash
# Deploy, check and operate the demo. This is the only command that people run. It finds what a name means and passes the work on to commands/.
# Usage: ./deployment/deploy.sh help
# Exit codes: 0 done, 1 failed or refused, 2 waiting for a person or for a rerun.
set -euo pipefail
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null && pwd -P)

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
  qualify [--model <name>] [<benchmark>...]
                                Measure the restricted model: latency, concurrency, throughput, coding. Results go to MLflow.
  gpu pause                     Stop the private models and remove the GPU machine
                                With --candidate: only the worker and the model of an evaluation
  gpu resume [--candidate] --zone <zone> --accept-cost
                                Start one GPU machine, which AWS bills until you pause it

Targets
  bootstrap                     With plan, validate and test: OpenShift GitOps itself
  platform                      Every stage of the Platform that Git has
TEXT
    each_stage | while IFS= read -r at; do echo "  $(module_of "$at")/${at##*/}"; done
    cat <<'TEXT'
  A stage also answers to its name alone, without the module and the number: openshift-ai-foundation.

Options
  --stage <stage>                 apply: only this stage, for a controlled rollout or recovery
  --component <ID>                validate, test: only this component, for example platform-mlflow. Repeat it for more.
  --gpu <zone>                    plan, apply: accept the cost of one GPU machine in this zone, which AWS bills until you pause it
  --revision <release or SHA>     plan, apply, validate, test: use this release, or an approved temporary pin, instead of main
  --test                          apply: also run the functional tests at the end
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
    for at in "$root"/gitops/platform/argocd/overlays/* "$root"/gitops/solutions/*/argocd/overlays/* "$root"/demos/*/gitops/argocd/overlays/*; do [[ ! -d $at ]] || echo "$at"; done
}
module_of() { local at=${1%/argocd/overlays/*}; at=${at%/gitops}; echo "${at##*/}"; }
# find_stage <name>: the directory of this stage. A module alone means its last stage, but never one for a candidate, which needs a second GPU. People name that one.
find_stage() {
    local at name module found=""
    while IFS= read -r at; do
        name=${at##*/} module=$(module_of "$at")
        [[ $1 != "$module" || $name != *-candidate ]] || continue
        case "$1" in "$module" | "$name" | "${name#[0-9][0-9]-}" | "$module/$name" | "$module/${name#[0-9][0-9]-}") found=$at ;; esac
    done < <(each_stage)
    [[ -n $found ]] || refuse "Git has no stage $1."
    echo "$found"
}

# ---- Commands ----
command=${1:-help}
shift $(($# > 0 ? 1 : 0))
case "$command" in
    help | -h | --help) help; exit 0 ;;
    status | gpu | preflight | bootstrap | qualify) run "$command" "$@" ;;
    plan | apply | validate | test) ;;
    *) refuse "Unknown command: $command." ;;
esac
target="" component="" options=()
while (($#)); do
    case "$1" in
        --stage | --component | --gpu | --revision)
            [[ -n ${2:-} && $2 != -* ]] || refuse "$1 needs a value."
            if [[ $1 == --stage ]]; then
                [[ -z $target && $command == apply ]] || refuse "--stage belongs to apply and replaces the target."
                target=$2 options+=(--only)
            else
                [[ $1 != --component ]] || component=true
                options+=("$1" "$2")
            fi
            shift ;;
        -*) options+=("$1") ;;
        *) [[ -z $target ]] || refuse "Name one target."; target=$1 ;;
    esac
    shift
done
set -- ${options[@]+"${options[@]}"}
if [[ -n $component ]]; then
    [[ $command == validate || $command == test ]] || refuse "A component is deployed with its stage."
    [[ -z $target ]] || refuse "Name a target or components, not both."
    run validate "$command" "$@"
fi
[[ -n $target ]] || refuse "Name a target."
case "$command $target" in
    "plan bootstrap") run bootstrap --plan "$@" ;;
    "validate bootstrap") run validate-bootstrap "$@" ;;
    "test bootstrap") run step test bootstrap "$@" ;;
    "apply bootstrap") refuse "Use the command bootstrap." ;;
esac
stage=$(find_stage "$target") || exit 1
case "$command" in
    plan) run apply "$stage" --plan "$@" ;;
    apply) run apply "$stage" "$@" ;;
    *) run validate "$command" "$stage" "$@" ;;
esac

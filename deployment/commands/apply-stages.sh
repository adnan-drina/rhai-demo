#!/usr/bin/env bash
# Deploy a module stage by stage up to the named one, then show whether it is ready.
# Arguments: <stage directory> [--approve-install-plan <build>... --take-over <name>...] [--revision <release or commit SHA>] [--test]
# It continues at the stage that the cluster is at. apply.sh deploys each stage and stops for every approval that is missing.
# What one stage has shown counts for the next ones, but only within this command. Nothing is stored, so every new run establishes the state again.
# The complete check of every component follows once, at the end.
# Side effects: those of apply.sh. With --test also those of the functional tests.
# Exit codes: 0 deployed, 1 failed, 2 waiting for a person or a rerun. With --test, 0 also means that the functional tests pass.
set -euo pipefail
# shellcheck source=../lib/gitops.sh
source "$(dirname "${BASH_SOURCE[0]}")/../lib/gitops.sh"
begin
stage=$(stage_directory "${1:-}") || bad_usage
shift
tests="" revision_options=() previous=""
for option; do
    [[ ! $option =~ ^--(plan|through|continued|tested)$ ]] || bad_usage
    [[ $option != --test ]] || tests=true
    [[ $previous != --revision ]] || revision_options=(--revision "$option")
    previous=$option
done
module=${stage%/*} name=${stage##*/}
guard

# Without a match, Git changed since the last deployment. The first stage that keeps every component of the cluster continues from there.
live=$(live_set "$(render "$root/$stage" | jq -r .metadata.name)") && deployed=$(deployed_stages) || stop PENDING "The ApplicationSet could not be read" "Resolve access, then rerun."
first=$(grep "^$module/" <<<"$deployed") || first=""
if [[ -z $first && $live != null ]]; then
    for at in "$root/$module"/*; do
        generated "${at#"$root"/}" | jq -se --argjson live "$live" '[$live.spec.generators[]?.list.elements[]?.name] - map(.name) == []' >/dev/null || continue
        first=${at#"$root"/}
        break
    done
    [[ -n $first ]] || stop FAIL "The cluster has components that no stage in Git deploys" "Compare: ./deployment/deploy.sh status. Nothing was changed."
fi
# apply.sh refuses to go back to an earlier stage and names the reason.
[[ ! $first > $stage ]] || first=$stage

summary() { printf '\nSummary · %s\n' "$name"; }
done_so_far=none code=0 continued=() below=""
for at in "$root/$module"/*; do
    at=${at#"$root"/}
    [[ ! $at < $first ]] || continue
    "$BASH" "$root/deployment/commands/apply.sh" "$at" --through "$stage" "$@" ${continued[@]+"${continued[@]}"} | tee "$work/stage" || code=$?
    if ((code)); then
        summary
        report INFO "Deployed in this run: $done_so_far"
        report INFO "Stopped at ${at##*/}. Nothing after it was started" "Follow the finding above, then rerun the same command. It continues here."
        finished=true
        exit "$code"
    fi
    if [[ $done_so_far == none ]]; then done_so_far=${at##*/}; else done_so_far="$done_so_far, ${at##*/}"; fi
    # The functional tests below a profile, solution or demo run once, where the first stage of it starts.
    shown=$(sed -n 's/^  PASS     Ready and tested: //p' "$work/stage")
    below=${shown:-$below}
    [[ $at != "$stage" ]] || break
    continued=(--continued ${below:+--tested "$below"})
done

# ---- Deployed is not ready, and ready is not validated. ----
"$BASH" "$root/deployment/commands/validate.sh" validate "$root/$stage" --continued ${revision_options[@]+"${revision_options[@]}"} || code=$?
tested=0
if [[ -n $tests ]] && ((code == 0)); then "$BASH" "$root/deployment/commands/validate.sh" test "$root/$stage" --continued ${below:+--tested "$below"} ${revision_options[@]+"${revision_options[@]}"} || tested=$?; fi
summary
report PASS "Deployed: every stage up to $name"
case $code in
    0) report PASS "Ready: all services and all required capacity work" ;;
    2) report INFO "Not ready yet, for the reasons above" "Check again with: ./deployment/deploy.sh validate $name" ;;
    *) report FAIL "Not ready, because a check above failed" ;;
esac
if [[ -z $tests ]]; then report INFO "Not validated: no functional test ran" "When it is ready, run: ./deployment/deploy.sh test $name"
elif ((code)); then report PENDING "Not validated: the functional tests need everything to be ready" "When it is ready, run: ./deployment/deploy.sh test $name"
elif ((tested == 2)); then report PENDING "Not validated: a functional test is pending"
elif ((tested)); then report FAIL "Not validated: a functional test failed or none exists"
elif [[ -n $(validates "$stage") ]]; then report PASS "Validated: the functional tests of $(validates "$stage") pass"
else report INFO "Not validated: the functional tests pass, but $name is only a part of a profile or solution"; fi
finish

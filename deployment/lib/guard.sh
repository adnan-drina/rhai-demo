#!/usr/bin/env bash
# Source from Bash or an interactive zsh before live operations. Guard configuration stays local.
# Usage: source deployment/lib/guard.sh && load_env && check_oc_logged_in

load_env() {
    local self root line
    # zsh does not set BASH_SOURCE. Its %x prompt escape names the file that defines this function.
    if [[ -n ${ZSH_VERSION:-} && -z ${BASH_VERSION:-} ]]; then
        self=${(%):-%x}
    else
        self=${BASH_SOURCE[0]}
    fi
    root=$(cd "$(dirname "$self")/../.." >/dev/null && pwd -P) || return 1
    OPENSHIFT_API_URL=
    OPENSHIFT_ADMIN_USER=
    if [[ ! -f "$root/.env" || -L "$root/.env" ]]; then
        echo "Missing project-local .env. See env.example." >&2
        return 1
    fi
    # Read literal settings only. Do not execute shell code or inherit another project’s guard.
    while IFS= read -r line || [[ -n "$line" ]]; do
        case "$line" in
            OPENSHIFT_API_URL=*) OPENSHIFT_API_URL=${line#*=} ;;
            OPENSHIFT_ADMIN_USER=*) OPENSHIFT_ADMIN_USER=${line#*=} ;;
        esac
    done < "$root/.env"
}

check_oc_logged_in() {
    local server user
    # RHOAI_ALLOW_UNGUARDED_CLUSTER is deliberately unsupported.
    if [[ ${OPENSHIFT_API_URL:-} != https://?* || -z ${OPENSHIFT_ADMIN_USER:-} ]]; then
        echo "Set OPENSHIFT_API_URL, with https://, and OPENSHIFT_ADMIN_USER in .env. See env.example." >&2
        return 1
    fi
    server=$(oc --request-timeout=8s whoami --show-server 2>/dev/null) &&
        [[ "$server" == "$OPENSHIFT_API_URL" ]] || {
            echo "Unable to verify the intended OpenShift server." >&2
            return 1
        }
    user=$(oc --request-timeout=8s whoami 2>/dev/null) &&
        [[ "$user" == "$OPENSHIFT_ADMIN_USER" ]] || {
            echo "Unable to verify the intended OpenShift identity." >&2
            return 1
        }
}

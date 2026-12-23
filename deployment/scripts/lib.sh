#!/usr/bin/env bash
# Source from Bash or an interactive zsh before live operations. Guard configuration stays local.
# Usage: source deployment/scripts/lib.sh && load_env && check_oc_logged_in

load_env() {
    local self root line
    # zsh does not set BASH_SOURCE. Its %x prompt escape names the file that defines this function.
    if [[ -n ${ZSH_VERSION:-} && -z ${BASH_VERSION:-} ]]; then
        self=${(%):-%x}
    else
        self=${BASH_SOURCE[0]}
    fi
    root=$(cd "$(dirname "$self")/../.." >/dev/null && pwd -P) || return 1
    RHOAI_EXPECTED_API_SERVER=
    RHOAI_EXPECTED_USER=
    if [[ ! -f "$root/.env" || -L "$root/.env" ]]; then
        echo "Missing project-local .env. See env.example." >&2
        return 1
    fi
    # Read literal settings only. Do not execute shell code or inherit another project’s guard.
    while IFS= read -r line || [[ -n "$line" ]]; do
        case "$line" in
            RHOAI_EXPECTED_API_SERVER=*) RHOAI_EXPECTED_API_SERVER=${line#*=} ;;
            RHOAI_EXPECTED_USER=*) RHOAI_EXPECTED_USER=${line#*=} ;;
        esac
    done < "$root/.env"
}

check_oc_logged_in() {
    local server user
    # RHOAI_ALLOW_UNGUARDED_CLUSTER is deliberately unsupported.
    if [[ ${RHOAI_EXPECTED_API_SERVER:-} != https://?* || -z ${RHOAI_EXPECTED_USER:-} ]]; then
        echo "Configure the full expected HTTPS API server and user in .env." >&2
        return 1
    fi
    server=$(oc --request-timeout=8s whoami --show-server 2>/dev/null) &&
        [[ "$server" == "$RHOAI_EXPECTED_API_SERVER" ]] || {
            echo "Unable to verify the intended OpenShift server." >&2
            return 1
        }
    user=$(oc --request-timeout=8s whoami 2>/dev/null) &&
        [[ "$user" == "$RHOAI_EXPECTED_USER" ]] || {
            echo "Unable to verify the intended OpenShift identity." >&2
            return 1
        }
}

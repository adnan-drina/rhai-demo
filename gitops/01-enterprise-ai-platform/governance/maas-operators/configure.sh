#!/usr/bin/env bash
# Enable the Connectivity Link pages in the OpenShift web console. Normally called by the shared deploy.sh, after the Operator is ready.
# Usage: configure.sh [--plan]
# Side effects: adds one entry to the console Operator’s list of enabled plugins. It is no manifest, because several Operators share that list.
# Changes nothing if the plugin is already enabled. Exit codes: 0 done, 1 failed.
set -euo pipefail
here=$(dirname "${BASH_SOURCE[0]}")
# shellcheck source=../../../../deployment/scripts/components.sh
source "$here/../../../../deployment/scripts/components.sh"
PLUGIN=kuadrant-console-plugin
guard
if [[ ${1:-} == --plan ]]; then
    [[ $(plugin_state) == enabled ]] || report INFO "Would enable the console plugin $PLUGIN"
else
    enable_plugin
fi
finish

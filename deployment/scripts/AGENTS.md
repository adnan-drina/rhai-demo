# Operational scripts

Apply [decision 0009](../../docs/decisions/0009-bash-first-automation.md) to operational scripts in every module. Read the [lifecycle review](../../CONTRIBUTING.md#platform-lifecycle) before changing an installation, upgrade or retirement step.

- Use Bash with `set -euo pipefail`. Describe usage, side effects and rerun behavior. Resolve paths from the script. Keep the cluster guard in [lib.sh](lib.sh), reusable functions in [operations.sh](operations.sh) and component functions in [components.sh](components.sh). Leave functions that only bootstrap or one component uses beside their scripts.
- Use `oc` with explicit namespaces, `jq` for JSON, Ruby’s standard YAML library for YAML, `curl` for HTTP and Git for revision checks. Avoid Python for routine shell work.
- For live operations, source the shared library, then run `load_env` and `check_oc_logged_in` before other cluster calls. Abort on any error. Never switch target or identity after verification. Use bounded requests and waits.
- Keep deployment idempotent. Validate dependencies, ownership, permissions and prerequisites read-only before the first write. Keep persistent state in GitOps. Separate task scripts from deployment.
- Keep validation read-only. Report actionable evidence, including a user-visible outcome. Exit 0 for pass, 1 for failure and 2 for pending or warnings. Treat guard errors as failures. Test expected success, a controlled failure and rerun behavior.
- Keep credentials out of Git, logs, traces and command arguments. Pass sensitive data through protected input streams. Never print raw Secrets or use shell tracing around credentials.

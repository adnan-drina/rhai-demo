#!/usr/bin/env bash
# Light checks of the files in Git: structure, links, syntax, rendering, component contract and governance. Read-only and without a cluster.
# Usage: bash .agents/tools/check-harness.sh
# They say nothing about how a product behaves. That needs a deployment. See CONTRIBUTING.md.
# Exit codes: 0 passed, 1 failed or a check could not run, 2 passed except that protected changes wait for the owner’s review.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.."
(($# == 0)) || { sed -n '3s/^# //p' "${BASH_SOURCE[0]}" >&2; exit 1; }

failed=
# run <name> <command>...: name a failed check and continue with the independent ones.
run() {
    local name=$1
    shift
    "$@" || { echo "FAILED: $name" >&2; failed=true; }
}

shell_syntax() { git ls-files -z --cached --others --exclude-standard '*.sh' | { code=0; while IFS= read -r -d '' file; do [[ ! -f $file ]] || bash -n "$file" || code=1; done; exit "$code"; }; }
quiet() { "$@" >/dev/null; }
python_syntax() { python3 -B -c 'import ast, sys; [ast.parse(open(p, encoding="utf-8").read(), p) for p in sys.argv[1:]]' .agents/hooks/*.py .agents/tools/*.py; }
# git grep exits 1 when it finds nothing. Any higher code means that it could not search.
whitespace() { local code=0; git grep --untracked -nIE '[[:blank:]]+$|^(<<<<<<<|>>>>>>>) ' || code=$?; ((code == 1)); }

run "Repository structure" ruby -E UTF-8 .agents/tools/check-structure.rb
run "Bash syntax" shell_syntax
run "Python syntax" python_syntax
run "Whitespace and conflict markers" whitespace
run "Smoke test manifests" quiet oc kustomize deployment/tests/functional/bootstrap-smoke-test/manifests
run "Component contract" bash deployment/commands/check-components.sh

review=0
python3 -B .agents/tools/check-governance.py || review=$?
((review == 0 || review == 3)) || { echo "FAILED: Governance check" >&2; failed=true; }
[[ -z $failed ]] || exit 1
((review == 0)) || { echo "PENDING: the owner reviews the protected changes above. All other checks passed." >&2; exit 2; }

#!/usr/bin/env bash
# Offline checks at three levels. Read-only. The regression suites use disposable directories and a fake oc.
# Usage: bash .agents/tools/check-harness.sh [--quick | --targeted <suite> [<scenario>...]... | --full]
#   --quick     Default. Governance, layout, decision records, links, syntax, component contracts, rendering and whitespace.
#   --targeted  Quick, then the named suites: components, bootstrap, preflight or harness. Scenarios narrow the suite before them.
#   --full      Quick, then every suite. CONTRIBUTING.md says which changes need it.
# Exit codes: 0 passed, 1 failed or a check could not run, 2 passed except that protected changes wait for the owner’s review.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.."

usage() { sed -n '3,6s/^# //p' "${BASH_SOURCE[0]}" >&2; exit 1; }
suites=()
case "${1:---quick}" in
    --quick) (($# <= 1)) || usage ;;
    --full) (($# == 1)) || usage; suites=(harness preflight bootstrap components) ;;
    --targeted)
        shift
        for word; do
            case "$word" in
                components | bootstrap | preflight | harness) suites+=("$word") ;;
                [a-z0-9]*) ((${#suites[@]})) || usage; suites[${#suites[@]}-1]+=" $word" ;;
                *) usage ;;
            esac
        done
        ((${#suites[@]})) || usage ;;
    *) usage ;;
esac

work=$(mktemp -d "${TMPDIR:-/tmp}/rhai-harness.XXXXXX")
trap 'rm -rf "$work"' EXIT
failed=
# run <name> <command>...: name a failed check and continue with the independent ones.
run() {
    local name=$1
    shift
    "$@" || { echo "FAILED: $name" >&2; failed=true; }
}

shell_syntax() { git ls-files -z --cached --others --exclude-standard '*.sh' | { code=0; while IFS= read -r -d '' file; do [[ ! -f $file ]] || bash -n "$file" || code=1; done; exit "$code"; }; }
python_syntax() { python3 -B -c 'import ast, sys; [ast.parse(open(p, encoding="utf-8").read(), p) for p in sys.argv[1:]]' .agents/hooks/*.py .agents/tools/*.py; }
bootstrap_renders() { local dir; for dir in deployment/bootstrap/*/ deployment/tests/functional/bootstrap-smoke-test/manifests/; do oc kustomize "$dir" >/dev/null || return 1; done; }
# git grep exits 1 when it finds nothing. Any higher code means that it could not search.
whitespace() { local code=0; git grep --untracked -nIE '[[:blank:]]+$|^(<<<<<<<|>>>>>>>) ' || code=$?; ((code == 1)); }

run "Repository structure" ruby -E UTF-8 .agents/tools/check-structure.rb
run "Bash syntax" shell_syntax
run "Python syntax" python_syntax
run "Whitespace and conflict markers" whitespace
run "Bootstrap manifests" bootstrap_renders
run "Component contract" bash deployment/commands/check-components.sh

# suite <name> [<scenario>...]
suite() {
    local name=$1
    shift
    case "$name" in
        harness) python3 -B .agents/tools/test-harness.py "$@" ;;
        preflight) bash deployment/tests/regression/preflight.sh "$@" ;;
        bootstrap) bash deployment/tests/regression/bootstrap.sh "$@" ;;
        components) bash deployment/tests/regression/components.sh "$@" ;;
    esac
}
# Each suite already runs about as many scenarios at once as a computer has cores, so the suites follow each other. Together they compete for the
# processor, and scenarios with a time limit fail for no other reason. A passing suite prints one line, a failing one its failures.
for item in ${suites[@]+"${suites[@]}"}; do
    start=$SECONDS
    # shellcheck disable=SC2086
    if suite $item >"$work/suite" 2>&1; then
        echo "Passed: $item · $(grep -E '^[0-9]+ scenarios$|^Ran [0-9]+ tests' "$work/suite" | sed 's/ in .*//') · $((SECONDS - start)) s"
    else
        grep -v '^ok ' "$work/suite" >&2 || true
        echo "FAILED: $item regression tests" >&2
        failed=true
    fi
done

review=0
python3 -B .agents/tools/check-governance.py || review=$?
((review == 0 || review == 3)) || { echo "FAILED: Governance check" >&2; failed=true; }
[[ -z $failed ]] || exit 1
((review == 0)) || { echo "PENDING: the owner reviews the protected changes above. All other checks passed." >&2; exit 2; }

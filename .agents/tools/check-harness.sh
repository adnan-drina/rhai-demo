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
bootstrap_renders() { local dir; for dir in gitops/bootstrap/manifests/*/ gitops/bootstrap/tests/smoke-test/manifests/; do oc kustomize "$dir" >/dev/null || return 1; done; }
# git grep exits 1 when it finds nothing. Any higher code means that it could not search.
whitespace() { local code=0; git grep --untracked -nIE '[[:blank:]]+$|^(<<<<<<<|>>>>>>>) ' || code=$?; ((code == 1)); }

run "Repository structure" ruby -E UTF-8 .agents/tools/check-structure.rb
run "Bash syntax" shell_syntax
run "Python syntax" python_syntax
run "Whitespace and conflict markers" whitespace
run "Bootstrap manifests" bootstrap_renders
run "Component contract" ./deployment/scripts/validate-components.sh

# suite <name> [<scenario>...]
suite() {
    local name=$1
    shift
    case "$name" in
        harness) python3 -B .agents/tools/test-harness.py "$@" ;;
        preflight) bash deployment/scripts/test-preflight.sh "$@" ;;
        bootstrap) bash gitops/bootstrap/tests/test-bootstrap.sh "$@" ;;
        components) bash deployment/scripts/test-components.sh "$@" ;;
    esac
}
# The suites are independent, so they run at the same time. A passing suite prints one line, a failing one its failures.
pids=() start=$SECONDS
for i in ${suites[@]+"${!suites[@]}"}; do
    # shellcheck disable=SC2086
    { code=0; suite ${suites[i]} >"$work/$i" 2>&1 || code=$?; echo "$((SECONDS - start)) s" >"$work/$i.time"; exit "$code"; } &
    pids[i]=$!
done
for i in ${suites[@]+"${!suites[@]}"}; do
    if wait "${pids[i]}"; then
        echo "Passed: ${suites[i]} · $(grep -E '^[0-9]+ scenarios$|^Ran [0-9]+ tests' "$work/$i" | sed 's/ in .*//') · $(cat "$work/$i.time")"
    else
        grep -v '^ok ' "$work/$i" >&2 || true
        echo "FAILED: ${suites[i]} regression tests" >&2
        failed=true
    fi
done

review=0
python3 -B .agents/tools/check-governance.py || review=$?
((review == 0 || review == 3)) || { echo "FAILED: Governance check" >&2; failed=true; }
[[ -z $failed ]] || exit 1
((review == 0)) || { echo "PENDING: the owner reviews the protected changes above. All other checks passed." >&2; exit 2; }

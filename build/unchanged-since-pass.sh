#!/usr/bin/env bash
#
# unchanged-since-pass.sh - print whether a scheduled run has nothing new to
# test: `true` where the workflow's previous run on main passed and tested the
# same inputs, and `false` otherwise.
#
# Usage: build/unchanged-since-pass.sh <workflow file> <inputs file> [event]
#
# <workflow file> is the workflow's name under .github/workflows, such as
# nightly-wasm.yml. <inputs file> holds one line for each thing the run
# depends on, with its version. Each run, a skipped one included, uploads that
# file as the artifact `tested-inputs`, which is what the next run compares
# with. [event] counts only the runs that event started.
#
# The previous run has to have passed. A run that failed, was cancelled, or
# whose artifact has expired is followed by one that tests, so a skipped run is
# never green after a red one.
#
# Reads GH_TOKEN and GITHUB_REPOSITORY. A re-run always tests, so re-running a
# skipped run is how to make it test.

set -euo pipefail

if [ $# -lt 2 ]; then
    echo "usage: build/unchanged-since-pass.sh <workflow file> <inputs file> [event]" >&2
    exit 2
fi

workflow=$1
inputs=$2
event=${3:-}

changed() {
    echo "unchanged-since-pass: testing: $1" >&2
    echo false
    exit 0
}

[ "${GITHUB_RUN_ATTEMPT:-1}" = 1 ] || changed "this is a re-run"

previous=$(gh api "repos/$GITHUB_REPOSITORY/actions/workflows/$workflow/runs?branch=main&status=completed&per_page=1${event:+&event=$event}" \
    --jq '.workflow_runs[0] | select(. != null) | "\(.id) \(.conclusion)"')

[ -n "$previous" ] || changed "there is no previous run"

run=${previous% *}
conclusion=${previous#* }

[ "$conclusion" = success ] || changed "the previous run, $run, ended in $conclusion"

directory=$(mktemp -d)
trap 'rm -rf "$directory"' EXIT

gh run download "$run" --repo "$GITHUB_REPOSITORY" -n tested-inputs -D "$directory" 2>/dev/null \
    || changed "run $run has no record of what it tested"

if ! difference=$(diff "$directory/$(basename "$inputs")" "$inputs"); then
    changed "since run $run:"$'\n'"$difference"
fi

echo "unchanged-since-pass: run $run passed with the same inputs" >&2
echo true

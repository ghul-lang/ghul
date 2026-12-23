#!/usr/bin/env bash
#
# test-lists.sh - print one of the three lists the integration tests fall
# into, one test directory a line. Every test is in exactly one of them.
#
#   named     the tests that name their targets, in build_targets or with
#             --target in their flags. A run builds each for the targets it
#             names.
#   programs  the tests that name none and run a program: the execution tests,
#             and the semantic tests with a run.expected. They mean the same on
#             every target, so a pull request builds each for one of .NET and
#             llvm, picked by ghul-test's --spread.
#   rest      everything else: tests of a diagnostic, which the front end
#             reports for every target, and the conformance grid. A pull
#             request builds them for llvm only.
#
# A test inside another test's directory isn't listed where that one is, as
# ghul-test finds it from there.
#
# An execution test with a fail.expected is in `rest`: it stops at a
# diagnostic, so .NET adds nothing to it.
#
# Usage: build/test-lists.sh named|programs|rest
#        (from the repository root)

set -euo pipefail

export LC_ALL=C

usage() {
    echo "usage: build/test-lists.sh named|programs|rest" >&2
    exit 2
}

[ $# -eq 1 ] || usage

case "$1" in
    named | programs | rest) wanted=$1 ;;
    *) usage ;;
esac

names_targets=$(mktemp)
trap 'rm -f "$names_targets"' EXIT

find integration-tests -name '.targets*' -prune -o -name test.json -print0 |
    xargs -0 grep -lE -- '"build_targets"|--target[ =]' | sort > "$names_targets"

# Leaves out a directory that is inside another of the list's.
outermost() {
    awk '{ listed[$0] = 1; order[NR] = $0 }
        END {
            for (i = 1; i <= NR; i++) {
                parent = order[i]
                while (sub(/\/[^\/]*$/, "", parent) && !(parent in listed)) { }
                if (!(parent in listed)) print order[i]
            }
        }'
}

if [ "$wanted" = named ]; then
    sed 's|/test\.json$||' "$names_targets" | outermost
    exit
fi

find integration-tests -name '.targets*' -prune -o -name test.json -print | sort | comm -23 - "$names_targets" |
while IFS= read -r settings; do
    test=${settings%/test.json}

    if [[ $test == integration-tests/execution/* && ! -e $test/fail.expected ]]; then
        list=programs
    elif [[ $test == integration-tests/semantic/* && -e $test/run.expected ]]; then
        list=programs
    else
        list=rest
    fi

    [ "$list" != "$wanted" ] || echo "$test"
done | outermost

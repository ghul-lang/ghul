#!/usr/bin/env bash
#
# llvm-analysis-tests.sh - build the analysis tests' client for llvm and run
# it against an analyser reading the runtime from its sources, with no .NET.
#
# Usage: build/llvm-analysis-tests.sh <work> <ghul-testing> <analyser> <compiler command...>
#
# <work> holds the libraries.rsp that llvm-self-sources.sh writes, naming the
# runtime's sources; the analyser is given the same. The client is compiled
# from analysis-tests/src, analysis-protocol/src, the runtime and
# ghul-testing's sources into analysis-tests/bin/llvm/analysis-tests, beside a
# link to the fixtures, since it finds its project and fixtures from where it
# runs. <analyser> is the compiler the tests start in analysis mode: one built
# for llvm, or a .dll run under dotnet. The compiler links with the ghul-llvm
# on the PATH or in GHUL_LLVM. Arguments for the runner go in
# ANALYSIS_TEST_ARGUMENTS, else every test runs, one per processor, each
# stopped after five minutes without finishing. Exits nonzero if the client
# fails to build or a test fails.
set -euo pipefail

if [ $# -lt 4 ]; then
    echo "usage: build/llvm-analysis-tests.sh <work> <ghul-testing> <analyser> <compiler command...>" >&2
    exit 2
fi

root=$(cd "$(dirname "$0")/.." && pwd)
work=$(cd "$1" && pwd)
testing=$(cd "$2" && pwd)
analyser=$3
shift 3

case $analyser in
    /*) ;;
    *) analyser=$(pwd)/$analyser ;;
esac

directory=$work/analysis-tests
output=$root/analysis-tests/bin/llvm
mkdir -p "$directory" "$output"

{
    cat "$work/libraries.rsp"
    echo --library-source
    echo "ghul-testing@$(tr -d '[:space:]' < "$testing/VERSION")=$testing"
    find "$testing/src" -name '*.ghul' | sort
} > "$directory/libraries.rsp"

{
    find "$root/analysis-protocol/src" "$root/analysis-tests/src" -name '*.ghul' | sort
} > "$directory/sources.rsp"

start=$(date +%s)

# Built unoptimised, as the compiler's unit tests are: the tests spend their
# time in the analyser, not the client.
if ! "$@" --target llvm --rtti-roots --optimise 0 --entry analysis_tests_entry -o "$output/analysis-tests" @"$directory/libraries.rsp" @"$directory/sources.rsp" > "$directory/build.log" 2>&1; then
    grep -v ': warn: ' "$directory/build.log" || true
    echo "the analysis tests' client failed to build"
    exit 1
fi

ln -sfn ../../fixtures "$output/fixtures"

echo "analysis tests' client built: $(( $(date +%s) - start ))s"

cd "$root"

arguments=${ANALYSIS_TEST_ARGUMENTS:-"--parallel $(nproc) --timeout 300"}

# shellcheck disable=SC2086
ANALYSIS_TESTS_ANALYSER=$analyser \
ANALYSIS_TESTS_TARGET=llvm \
ANALYSIS_TESTS_LIBRARIES=$work/libraries.rsp \
    "$output/analysis-tests" --format text $arguments

#!/usr/bin/env bash
#
# llvm-library-tests.sh - build the WebAssembly, LLVM and x86-64
# libraries' unit tests on the ghul-testing runner for llvm, and run them.
#
# Usage: build/llvm-library-tests.sh <work> <ghul-testing> <compiler command...>
#
# <work> holds the libraries.rsp that llvm-self-sources.sh writes, naming the
# runtime's sources. Each library's tests are compiled with the runtime, the
# library's sources under <library>/src, its tests under <library>/tests and
# ghul-testing's sources, into <work>/<library>-tests/<library>-tests, which
# runs every test. The compiler links with the ghul-llvm on the PATH or in
# GHUL_LLVM. Arguments for the runner go in UNIT_TEST_ARGUMENTS. Exits nonzero
# if any library's tests fail to build or a test fails.
set -euo pipefail

if [ $# -lt 3 ]; then
    echo "usage: build/llvm-library-tests.sh <work> <ghul-testing> <compiler command...>" >&2
    exit 2
fi

root=$(cd "$(dirname "$0")/.." && pwd)
work=$1
testing=$(cd "$2" && pwd)
shift 2

status=0

for library in wasm llvm x86; do
    directory=$work/$library-tests
    mkdir -p "$directory"

    {
        cat "$work/libraries.rsp"
        echo --library-source
        echo "ghul-testing@$(tr -d '[:space:]' < "$testing/VERSION")=$testing"
        find "$testing/src" -name '*.ghul' | sort
    } > "$directory/libraries.rsp"

    {
        # The x86-64 library reads modules made with the LLVM one.
        [ "$library" != x86 ] || find "$root/llvm/src" -name '*.ghul' -not -path '*/bin/*' -not -path '*/obj/*' | sort
        find "$root/$library/src" -name '*.ghul' -not -path '*/bin/*' -not -path '*/obj/*' | sort
        find "$root/$library/tests" -maxdepth 1 -name '*.ghul' | sort
    } > "$directory/sources.rsp"

    start=$(date +%s)

    # Built unoptimised, as the compiler's unit tests are: the run is short
    # and optimising would take most of the build time.
    if ! "$@" --target llvm --rtti-roots --optimise 0 --entry "${library}_tests_entry" -o "$directory/$library-tests" @"$directory/libraries.rsp" @"$directory/sources.rsp" > "$directory/build.log" 2>&1; then
        grep -v ': warn: ' "$directory/build.log" || true
        echo "the $library library's tests failed to build"
        status=1
        continue
    fi

    echo "$library library tests built: $(( $(date +%s) - start ))s"

    # shellcheck disable=SC2086
    "$directory/$library-tests" --format text ${UNIT_TEST_ARGUMENTS:-} || status=1
done

exit $status

#!/usr/bin/env bash
#
# llvm-objects.sh - build each program in object-tests as an object for a C
# program to link (--object), link it with the main.c beside it, and compare
# what that prints with run.expected, and the header written beside the object
# with object.h.expected.
#
# Each is compiled as C and as C++, by every one of gcc, clang and g++ the
# machine has.
#
# Usage: build/llvm-objects.sh <compiler> [scenario...]
#
# <compiler> is the compiler to test, a ghul.dll run with dotnet or a native
# compiler run directly. ghul-llvm is taken from GHUL_LLVM or the path, and the
# runtime library, core and runtime sources both, is read from
# libraries/ghul-runtime, or from GHUL_RUNTIME.
#
# With GHUL_OBJECTS_CAPTURE set, a scenario that builds writes what it printed
# and the header as what is expected, to be read before they are committed.

set -uo pipefail

if [ $# -lt 1 ]; then
    echo "usage: build/llvm-objects.sh <compiler> [scenario...]" >&2
    exit 2
fi

compiler=("$(cd "$(dirname "$1")" && pwd)/$(basename "$1")")
if [[ "${compiler[0]}" == *.dll ]]; then
    compiler=(dotnet "${compiler[0]}")
fi
shift

root="$(cd "$(dirname "$0")/.." && pwd)"
runtime="${GHUL_RUNTIME:-$root/libraries/ghul-runtime}"

scratch="$(mktemp -d)"
trap 'rm -rf "$scratch"' EXIT

# The libraries are source: their root and version, then each source file.
{
    echo "--library-source"
    echo "ghul-runtime@$(tr -d '[:space:]' < "$runtime/VERSION")=$runtime"
    (cd "$runtime" && find ghul-core/src ghul-runtime/src -name '*.ghul' | sort | sed "s#^#$runtime/#")
} > "$scratch/libraries.rsp"

scenarios=("$@")

if [ ${#scenarios[@]} -eq 0 ]; then
    for dir in "$root"/object-tests/*/; do
        scenarios+=("$(basename "$dir")")
    done
fi

failures=0

fail() {
    echo "FAILED: $1" >&2
    shift
    head -20 "$@" 2>/dev/null | sed 's/^/    /' >&2
    failures=$((failures + 1))
}

for scenario in "${scenarios[@]}"; do
    dir="$root/object-tests/$scenario"
    work="$scratch/$scenario"
    mkdir -p "$work"

    if ! "${compiler[@]}" --target llvm --object -o "$work/object.o" "$dir"/*.ghul "@$scratch/libraries.rsp" > "$work/compile" 2>&1; then
        fail "$scenario did not build" "$work/compile"
        continue
    fi

    if [ -n "${GHUL_OBJECTS_CAPTURE:-}" ]; then
        cp "$work/object.h" "$dir/object.h.expected"
    fi

    if ! diff -u "$dir/object.h.expected" "$work/object.h" > "$work/header.diff"; then
        fail "$scenario: the header" "$work/header.diff"
    fi

    for c in gcc clang g++; do
        if ! command -v "$c" > /dev/null; then
            echo "skipped: $scenario: no $c here"
            continue
        fi

        language=c
        [ "$c" = g++ ] && language=c++

        if ! "$c" -Wall -Wextra -Werror -I "$work" -x "$language" "$dir/main.c" -x none "$work/object.o" -lm -o "$work/program" > "$work/link" 2>&1; then
            fail "$scenario: $c did not link it" "$work/link"
            continue
        fi

        timeout 60 "$work/program" > "$work/run.out" 2> "$work/run.err"
        status=$?

        if [ -n "${GHUL_OBJECTS_CAPTURE:-}" ] && [ "$status" -eq 0 ]; then
            cp "$work/run.out" "$dir/run.expected"
        fi

        if [ "$status" -ne 0 ] || ! diff -u "$dir/run.expected" "$work/run.out" > "$work/run.diff"; then
            fail "$scenario: linked by $c, exited $status" "$work/run.diff" "$work/run.err"
        else
            echo "ok: $scenario: $c"
        fi
    done
done

[ "$failures" -eq 0 ]

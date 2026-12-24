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
# Then it checks that an object written without LLVM (--x86-object) has a
# function that a library source exports, though nothing in the build calls it.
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

# What links such an object can call the function, which the compiler can't know.
check_library_export() {
    local work="$scratch/library-export"
    mkdir -p "$work/lib"

    printf '%s\n' 'namespace Lib is' '    @export("lib_answer")' '    answer() -> int => 42' 'si' > "$work/lib/lib.ghul"
    printf '%s\n' 'IO.Std.write_line("program")' > "$work/main.ghul"

    if ! "${compiler[@]}" --target llvm --x86-object --reached-library-bodies -o "$work/program.o" "@$scratch/libraries.rsp" \
        --library-source "lib@1.0.0=$work/lib" "$work/lib/lib.ghul" "$work/main.ghul" > "$work/compile" 2>&1; then
        fail "a library's export did not build" "$work/compile"
        return
    fi

    nm --defined-only "$work/program.o" > "$work/symbols"

    if grep -q ' T lib_answer$' "$work/symbols"; then
        echo "ok: an object has what a library exports"
    else
        fail "the object doesn't have lib_answer, which a library exports" "$work/compile"
    fi
}

# The warning is a line of its own, which an integration test doesn't compare.
check_reached_bodies_warning() {
    local work="$scratch/reached-warning"
    mkdir -p "$work"

    printf '%s\n' 'IO.Std.write_line("program")' > "$work/main.ghul"

    local with
    for with in "" "--rtti"; do
        # shellcheck disable=SC2086
        if ! "${compiler[@]}" --target llvm --x86-object --reached-library-bodies $with -o "$work/program.o" \
            "@$scratch/libraries.rsp" "$work/main.ghul" > "$work/compile" 2>&1; then
            fail "a program with --reached-library-bodies $with did not build" "$work/compile"
            return
        fi

        grep 'has no effect with' "$work/compile" > "$work/warning${with:+-with-rtti}" || true
    done

    if [ -s "$work/warning" ]; then
        fail "--reached-library-bodies warned although it has an effect" "$work/warning"
    elif grep -qx 'warning: --reached-library-bodies has no effect with --rtti' "$work/warning-with-rtti"; then
        echo "ok: --reached-library-bodies with --rtti gives a warning"
    else
        fail "--reached-library-bodies with --rtti gave no warning" "$work/compile"
    fi
}

if [ $# -eq 0 ]; then
    check_library_export
    check_reached_bodies_warning
fi

[ "$failures" -eq 0 ]

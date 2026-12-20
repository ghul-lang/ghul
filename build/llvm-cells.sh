#!/usr/bin/env bash
#
# llvm-cells.sh - build the scenarios in cell-tests as cells
# of one session, load them into the cell host one after another, and compare
# what they print with each scenario's run.expected.
#
# A scenario is a directory of namespace-less source files, one a cell, in the
# order of their names. A file named flags in it holds compiler flags every
# cell is built with. Cell N is compiled against the N-1 before it
# (--cell-link N-1), written as a shared object by ghul-llvm --emit=cell, and
# loaded by ghul-host after them, as a session would.
#
# Usage: build/llvm-cells.sh <compiler> <ghul-llvm dir> <host dir> [scenario...]
#
# <compiler> is the compiler to test, a ghul.dll run with dotnet or a native
# compiler run directly, <ghul-llvm dir> and <host dir> are the
# unpacked releases (each holding bin/), and the runtime library, core and
# runtime sources both, is read from libraries/ghul-runtime, or from
# GHUL_RUNTIME.
#
# A scenario's types.expected, where it has one, holds a line for each cell: its
# name, and the type its .cells.json gives for the value it ends on.
#
# A scenario's additions.limit, where it has one, holds a line for some of its
# cells: its name, and the most shared definitions its .symbols may list. A
# cell that compiles what is loaded already prints the right thing, slowly.
#
# With GHUL_CELLS_CAPTURE set, a scenario that runs writes what it printed as
# its run.expected, to be read before it is committed.

set -uo pipefail

if [ $# -lt 3 ]; then
    echo "usage: build/llvm-cells.sh <compiler> <ghul-llvm dir> <host dir> [scenario...]" >&2
    exit 2
fi

compiler=("$(cd "$(dirname "$1")" && pwd)/$(basename "$1")")
if [[ "${compiler[0]}" == *.dll ]]; then
    compiler=(dotnet "${compiler[0]}")
fi
tool="$(cd "$2" && pwd)/bin/ghul-llvm"
host="$(cd "$3" && pwd)/bin/ghul-host"
shift 3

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
    for dir in "$root"/cell-tests/*/; do
        scenarios+=("$(basename "$dir")")
    done
fi

failures=0

for scenario in "${scenarios[@]}"; do
    dir="$root/cell-tests/$scenario"
    work="$scratch/$scenario"
    mkdir -p "$work"

    cells=()
    objects=()
    built=true
    flags=()

    if [ -f "$dir/flags" ]; then
        read -ra flags < "$dir/flags"
    fi

    for source in $(ls "$dir"/*.ghul | sort); do
        cells+=("$source")
        name="$(basename "$source" .ghul)"

        if ! "${compiler[@]}" --target llvm "${flags[@]}" --cell-link $(( ${#cells[@]} - 1 )) \
                --llvm-output "$work/$name.ll" --llvm-no-link -o "$work/$name.out" \
                "${cells[@]}" "@$scratch/libraries.rsp" > "$work/$name.compile" 2>&1 \
            || ! "$tool" --emit=cell -O0 "$work/$name.ll" -o "$work/$name.so" > "$work/$name.emit" 2>&1; then
            echo "FAILED: $scenario: $name did not build" >&2
            cat "$work/$name.compile" "$work/$name.emit" 2>/dev/null | head -20 | sed 's/^/    /' >&2
            built=false
            break
        fi

        objects+=("$work/$name.so")
    done

    if ! $built; then
        failures=$((failures + 1))
        continue
    fi

    if [ -f "$dir/types.expected" ]; then
        for source in "${cells[@]}"; do
            name="$(basename "$source" .ghul)"
            echo "$name $(grep -o "{\"cell\":\"$name\"[^}]*}" "$work/$name.cells.json" | sed -nE 's/.*"type":"(([^"\\]|\\.)*)".*/\1/p')" | sed 's/ $//'
        done > "$work/types.out"

        if ! diff -u "$dir/types.expected" "$work/types.out" > "$work/types.diff"; then
            echo "FAILED: $scenario: types" >&2
            cat "$work/types.diff" >&2
            failures=$((failures + 1))
            continue
        fi
    fi

    if [ -f "$dir/additions.limit" ]; then
        within_limit=true

        while read -r name limit; do
            if [ ! -f "$work/$name.symbols" ]; then
                echo "FAILED: $scenario: $name has no .symbols" >&2
                within_limit=false
                continue
            fi

            count="$(wc -l < "$work/$name.symbols")"

            if [ "$count" -gt "$limit" ]; then
                echo "FAILED: $scenario: $name defines $count shared functions and globals, and should define at most $limit" >&2
                head -20 "$work/$name.symbols" >&2
                within_limit=false
            fi
        done < "$dir/additions.limit"

        if ! $within_limit; then
            failures=$((failures + 1))
            continue
        fi
    fi

    "$host" "${objects[@]}" > "$work/run.out" 2> "$work/run.err"
    status=$?

    if [ -n "${GHUL_CELLS_CAPTURE:-}" ] && [ "$status" -eq 0 ]; then
        cp "$work/run.out" "$dir/run.expected"
    fi

    if [ "$status" -ne 0 ] || ! diff -u "$dir/run.expected" "$work/run.out" > "$work/run.diff"; then
        echo "FAILED: $scenario: exited $status" >&2
        cat "$work/run.diff" "$work/run.err" 2>/dev/null | head -40 >&2
        failures=$((failures + 1))
    else
        echo "ok: $scenario"
    fi
done

[ "$failures" -eq 0 ]

#!/usr/bin/env bash
#
# x86-cells.sh - build the scenarios in cell-tests as cells that the compiler
# links itself, without LLVM, load them into one running program, and compare
# what they print with each scenario's run.expected.
#
# build/cell_loader.ghul is the first cell of every session: a program of its
# own, which holds the runtime and the garbage collector written in ghūl. Each
# later cell is linked for an address of its own (--x86-base), and refers to
# what is loaded already by its address. Every scenario runs twice, the second
# time collecting at every allocation, or at every 100th for the one with
# threads. A native compiler also builds its cells through one --fork-server,
# with --first-cell-symbols and --unchecked-libraries, which has to write the
# same bytes.
#
# A scenario's sizes file, if it has one, holds the name of a cell and the most
# bytes that it can have on each line, so a cell that includes again what an
# earlier one defines fails.
#
# Each directory in a scenario's directory named library-sources is a source library
# that every cell is built with, and that the first cell holds.
#
# A cell is a file, or a directory whose files are one cell that --cell-name
# names after it. No later cell is built against a directory's cell.
#
# build/llvm-cells.sh builds the same scenarios through LLVM, and checks their
# diagnostics too. One whose cells don't all compile is left to it.
#
# Usage: build/x86-cells.sh <compiler> [scenario...]
#
# <compiler> is the compiler to test, a ghul.dll run with dotnet or a native
# compiler run directly. ghul-llvm is taken from GHUL_LLVM or the path, for the
# C library beside it, and the runtime library from libraries/ghul-runtime, or
# from GHUL_RUNTIME, which has to be 64.6.0 or later.

set -uo pipefail

if [ $# -lt 1 ]; then
    echo "usage: build/x86-cells.sh <compiler> [scenario...]" >&2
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
trap 'rm -rf "${scratch:?}"' EXIT

{
    echo "--library-source"
    echo "ghul-runtime@$(tr -d '[:space:]' < "$runtime/VERSION")=$runtime"
    (cd "$runtime" && find ghul-core/src ghul-runtime/src -name '*.ghul' | sort | sed "s#^#$runtime/#")
} > "$scratch/libraries.rsp"

options=(--target native --x86-no-llvm --llvm-collector ghul --optimise 0)
loader="$root/build/cell_loader.ghul"

# Linux starts a program's heap at a random place in the 1 GB after the program,
# so the cells go after that.
first_address=$(( 0x50000000 ))

if [ $# -gt 0 ]; then
    scenarios=("$@")
else
    scenarios=()

    for dir in "$root"/cell-tests/*/; do
        [ -e "$dir/diagnostics.expected" ] || scenarios+=("$(basename "$dir")")
    done
fi

# Builds the loader with a scenario's flags, unless one is there. The cells of a
# session all have to be built with the same ones.
build_loader() {
    [ -e "$1/cell_loader" ] && return
    mkdir -p "$1"

    if ! "${compiler[@]}" "${options[@]}" "${flags[@]}" --cell-link 0 -o "$1/cell_loader" \
        "@$scratch/libraries.rsp" "$loader" > "$1/loader.log" 2>&1; then
        echo "FAILED: the loader did not build" >&2
        head -20 "$1/loader.log" >&2
        exit 1
    fi
}

failures=0

for scenario in "${scenarios[@]}"; do
    dir="$root/cell-tests/$scenario"
    flags=()
    [ -f "$dir/flags" ] && read -r -a flags < "$dir/flags"

    for library in "$dir"/library-sources/*/; do
        [ -d "$library" ] && flags+=(--library-source "$(basename "$library")@1.0.0=${library%/}" "$library"*.ghul)
    done

    built="$scratch/loader-$(echo "${flags[*]}" | sha256sum | cut -c1-16)"
    build_loader "$built"

    work="$scratch/$scenario"
    mkdir -p "$work/alone"
    cp "$built/cell_loader.symbols" "$work/"

    cells=("$loader")
    images=()
    failed=""

    for source in $(find "$dir" -mindepth 1 -maxdepth 1 \( -name '*.ghul' -o -type d ! -name library-sources \) | sort); do
        name="$(basename "$source" .ghul)"
        named=()
        files=("$source")

        if [ -d "$source" ]; then
            named=(--cell-name "$name")
            files=("$source"/*.ghul)

            if [ -f "$source/flags" ]; then
                read -r -a own < "$source/flags"
                named+=("${own[@]}")
            fi
        fi

        printf '%s\n' "${options[@]}" "${flags[@]}" --cell-link ${#cells[@]} "${named[@]}" \
            --x86-base "$(printf '0x%x' $(( first_address + (${#images[@]} + 2) * 0x1000000 )))" -o "$work/$name" \
            "@$scratch/libraries.rsp" "${cells[@]}" "${files[@]}" > "$work/$name.rsp"

        if ! "${compiler[@]}" "@$work/$name.rsp" > "$work/$name.compile" 2>&1; then
            echo "FAILED: $scenario: $name did not build" >&2
            grep -v ': warn: ' "$work/$name.compile" | head -20 | sed 's/^/    /' >&2
            failed=1
            break
        fi

        images+=("$work/$name")
        [ -d "$source" ] || cells+=("$source")
    done

    if [ -z "$failed" ] && [ -f "$dir/sizes" ]; then
        while read -r name most; do
            size="$(stat -c %s "$work/$name")"

            if [ "$size" -gt "$most" ]; then
                echo "FAILED: $scenario: $name has $size bytes, and can have $most" >&2
                failed=1
            fi
        done < "$dir/sizes"
    fi

    if [ -z "$failed" ]; then
        # threads-in-cells counts the collections that one thread has time for
        # while others allocate.
        often=1
        [ "$scenario" = threads-in-cells ] && often=100

        for every in 0 $often; do
            COLLECT_EVERY=$every timeout 300 "$built/cell_loader" "${images[@]}" > "$work/run.out" 2> "$work/run.err"
            status=$?

            if ! diff -u "$dir/run.expected" "$work/run.out" > "$work/run.diff" || [ "$status" -ne 0 ]; then
                echo "FAILED: $scenario: exited $status with COLLECT_EVERY=$every" >&2
                cat "$work/run.diff" "$work/run.err" 2>/dev/null | head -40 >&2
                failed=1
                break
            fi
        done
    fi

    if [ -z "$failed" ] && [[ "${compiler[0]}" != dotnet ]]; then
        for image in "${images[@]}"; do
            mv "$image" "$image.symbols" "$work/alone/"
        done

        # The server reads the loader's addresses once, from where it was built.
        rm "$work/cell_loader.symbols"
        first=(--first-cell-symbols "$built/cell_loader.symbols")

        for image in "${images[@]}"; do
            printf '%s\n' "${first[@]}" | cat - "$image.rsp" > "$image.served.rsp"
            echo "$image.served.rsp"
        done | "${compiler[@]}" --fork-server --unchecked-libraries "${first[@]}" "${options[@]}" "${flags[@]}" --cell-link 0 --x86-base "$(printf '0x%x' $first_address)" \
            -o "$work/server.out" "@$scratch/libraries.rsp" > "$work/server.log" 2>&1

        for image in "${images[@]}"; do
            name="$(basename "$image")"
            cmp "$work/alone/$name" "$image" >&2 && cmp "$work/alone/$name.symbols" "$image.symbols" >&2 || failed=1
        done

        grep -q "fork-server served ${#images[@]} cold 0" "$work/server.log" || failed=1

        if [ -n "$failed" ]; then
            echo "FAILED: $scenario: a fork server builds the cells differently" >&2
            grep -v ': warn: \|^\*\*\*' "$work/server.log" | tail -20 | sed 's/^/    /' >&2
        fi
    fi

    if [ -n "$failed" ]; then
        failures=$((failures + 1))
    else
        echo "ok: $scenario"
    fi
done

[ "$failures" -eq 0 ]

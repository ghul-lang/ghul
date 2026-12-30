#!/usr/bin/env bash
#
# cell-program-check.sh - check that the compiler reports the same warnings and
# errors for a program that it compiles as a cell, with --cell-program, as for
# the same program on its own.
#
# Usage: build/cell-program-check.sh <native compiler> [directory...]
#
# Each <directory> holds one program. With none, the programs are every sixth
# of the tests in integration-tests/semantic that need no options and that every
# target can build. CELL_PROGRAM_EVERY=1 takes them all.
#
# The programs are only type-checked on their own, so errors about the entry
# point, which are only reported for a program that is built, aren't compared. The
# runtime library is read from libraries/ghul-runtime, or from GHUL_RUNTIME.
#
# CI doesn't run this: cell-tests has programs for the differences it found.

set -euo pipefail

export LC_ALL=C.UTF-8

if [ $# -lt 1 ]; then
    echo "usage: build/cell-program-check.sh <native compiler> [directory...]" >&2
    exit 2
fi

compiler="$(cd "$(dirname "$1")" && pwd)/$(basename "$1")"
shift

root="$(cd "$(dirname "$0")/.." && pwd)"
runtime="${GHUL_RUNTIME:-$root/libraries/ghul-runtime}"
loader="$root/build/cell_loader.ghul"
every="${CELL_PROGRAM_EVERY:-6}"

work="$(mktemp -d)"
trap 'rm -rf "${work:?}"' EXIT

programs=()

if [ $# -gt 0 ]; then
    for directory in "$@"; do
        programs+=("$(cd "$directory" && pwd)")
    done
else
    count=0

    for directory in "$root"/integration-tests/semantic/*/; do
        [ "$(tr -d '[:space:]' < "$directory/test.json" 2> /dev/null)" = "{}" ] || continue
        [ $((count++ % every)) -ne 0 ] || programs+=("${directory%/}")
    done
fi

{
    echo "--library-source"
    echo "ghul-runtime@$(tr -d '[:space:]' < "$runtime/VERSION")=$runtime"
    find "$runtime/ghul-core/src" "$runtime/ghul-runtime/src" -name '*.ghul' | sort
} > "$work/libraries.rsp"

options=(--target native --x86-no-llvm --llvm-collector ghul --optimise 0 --json-diagnostics)

"$compiler" "${options[@]}" --cell-link 0 -o "$work/cell_loader" "@$work/libraries.rsp" "$loader" > "$work/loader.log" 2>&1 \
    || { echo "the loader did not build" >&2; tail -20 "$work/loader.log" >&2; exit 1; }

# One process compiles all the cells, as in a session. What it reports for each
# ends with a line that says how the build went.
for i in "${!programs[@]}"; do
    {
        printf '%s\n' "${options[@]}" --cell-link 1 --cell-name program --cell-program \
            --first-cell-symbols "$work/cell_loader.symbols" --x86-base 0x52000000 -o "$work/$i.cell" \
            "@$work/libraries.rsp" "$loader"
        find "${programs[i]}" -name '*.ghul' | sort
    } > "$work/$i.rsp"

    echo "$work/$i.rsp"
done | "$compiler" --fork-server --unchecked-libraries "${options[@]}" --cell-link 0 --x86-base 0x52000000 \
    --first-cell-symbols "$work/cell_loader.symbols" -o "$work/server" "@$work/libraries.rsp" 2>&1 > /dev/null \
    | awk -v work="$work" '
        /^(\*\*\* succeeded \*\*\*|!!! failed !!!)/ { close(work "/" build + 0 ".cell.out"); build++; next }
        { print > (work "/" build + 0 ".cell.out") }'

check_alone() {
    local i="$1" directory="$2"

    find "$directory" -name '*.ghul' | sort > "$work/$i.sources"
    "$compiler" "${options[@]}" --type-check "@$work/libraries.rsp" "@$work/$i.sources" 2>&1 > /dev/null \
        | grep '^{' | grep -v '"code":"entry-point-' | sort > "$work/$i.alone" || true
}

for i in "${!programs[@]}"; do
    while [ "$(jobs -pr | wc -l)" -ge "${CELL_PROGRAM_JOBS:-4}" ]; do
        wait -n || true
    done

    check_alone "$i" "${programs[i]}" &
done

wait

different=0
reported=0

for i in "${!programs[@]}"; do
    touch "$work/$i.cell.out"
    grep '^{' "$work/$i.cell.out" | grep -v '"code":"entry-point-' | sort > "$work/$i.cell.sorted" || true
    [ ! -s "$work/$i.alone" ] || reported=$((reported + 1))

    if ! diff "$work/$i.alone" "$work/$i.cell.sorted" > "$work/$i.diff"; then
        echo "FAILED: ${programs[i]#"$root"/}: < alone, > as a cell"
        head -20 "$work/$i.diff"
        different=$((different + 1))
    fi
done

if [ "$reported" -eq 0 ]; then
    echo "FAILED: the compiler reported nothing for any of ${#programs[@]} programs" >&2
    exit 1
fi

echo "${#programs[@]} programs, $reported with warnings or errors, $different different"
[ "$different" -eq 0 ]

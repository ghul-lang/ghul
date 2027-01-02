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
# A cell is a file, or a directory whose files are one cell that --cell-name
# names after it. No later cell is built against a directory's cell. A file
# named flags in the directory holds more flags for that cell alone.
#
# Each directory in a scenario's directory named library-sources is a source library
# that every cell is built with.
#
# A scenario's types.expected, where it has one, holds a line for each cell: its
# name, and the type its .cells.json gives for the value it ends on.
#
# A scenario's diagnostics.expected, where it has one, holds every warning and
# error its cells' builds report, with the scenario's directory left out of
# every path. A cell that doesn't compile is then allowed, and is left out of
# the session as the REPL leaves it out: no later cell is built against it, and
# it isn't loaded.
#
# A scenario's additions.limit, where it has one, holds a line for some of its
# cells: its name, and the most shared definitions its .symbols may list. A
# cell that compiles what is loaded already prints the right thing, slowly.
#
# A native compiler then builds every cell again through one --fork-server for
# the scenario, which has to write the same module for each, from its snapshot.
# With no scenarios named, a server is also given a cell that does not compile,
# has a library file changed while it runs, and is given a program that uses
# reflection.
#
# Up to four scenarios are built at once, or as many as GHUL_CELLS_JOBS says.
# One that takes longer than five minutes, or GHUL_CELLS_LIMIT seconds, is
# stopped and fails, saying what it was doing.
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

# The files and directories that are a scenario's cells, in order.
cells_of() {
    find "$1" -mindepth 1 -maxdepth 1 \( -name '*.ghul' -o -type d ! -name library-sources \) | sort
}

limit="${GHUL_CELLS_LIMIT:-300}"

# Says what the check that is running does next, for one that is stopped.
doing() {
    echo "$1" > "$doing"
}

# Runs the function given after a check's name, and stops it and every process
# it started if it is still going after the limit.
within_limit() {
    local name="$1" check watch status
    shift
    doing="$scratch/$name.doing"
    doing "starting"

    # With job control on, each of these leads a process group.
    set -m
    "$@" &
    check=$!
    { sleep "$limit"; touch "$scratch/$name.stopped"; kill -KILL -- "-$check"; } > /dev/null 2>&1 &
    watch=$!
    set +m

    wait "$check" 2> /dev/null
    status=$?

    kill -KILL -- "-$watch" 2> /dev/null
    wait "$watch" 2> /dev/null

    if [ -e "$scratch/$name.stopped" ]; then
        echo "FAILED: $name: stopped after $limit s, while $(cat "$doing")" >&2
        return 1
    fi

    return "$status"
}

# Builds a scenario's cells again through a fork server, and compares each
# module and its .symbols and .cells.json with the ones a separate process
# wrote. Every cell is built in the directory the first build used, so that the
# server's builds read the same .symbols; the first build's files are kept aside.
check_fork_server() {
    local work="$1" name same=true
    shift

    mkdir -p "$work/alone"
    doing "building the cells through a fork server"

    for source in "$@"; do
        name="$(basename "$source" .ghul)"
        mv "$work/$name.ll" "$work/$name.symbols" "$work/$name.cells.json" "$work/alone/"
    done

    for source in "$@"; do
        echo "$work/$(basename "$source" .ghul).rsp"
    done | "${compiler[@]}" --fork-server --target llvm "${flags[@]}" --cell-link 0 --llvm-no-link \
        -o "$work/server.out" "@$scratch/libraries.rsp" > "$work/server.log" 2>&1

    for source in "$@"; do
        name="$(basename "$source" .ghul)"

        for file in "$name.ll" "$name.symbols" "$name.cells.json"; do
            if ! cmp "$work/alone/$file" "$work/$file" >&2; then
                same=false
            fi
        done
    done

    if ! grep -q "fork-server served $# cold 0" "$work/server.log"; then
        same=false
    fi

    if ! $same; then
        grep -v "^\*\*\*" "$work/server.log" | tail -20 | sed 's/^/    /' >&2
    fi

    $same
}

# Builds cells through one fork server: one that compiles, one that doesn't,
# the first again after a library file has changed, and again once it is put
# back. Only the third has to be built without the snapshot.
check_fork_server_recovers() {
    local work="$scratch/recovers" source pid statuses="" last
    mkdir -p "$work/library"
    cp -r "$runtime/ghul-core" "$runtime/ghul-runtime" "$runtime/VERSION" "$work/library/"
    sed "s#$runtime#$work/library#g" "$scratch/libraries.rsp" > "$work/libraries.rsp"
    source="$(sed -n 3p "$work/libraries.rsp")"
    cp "$source" "$work/unchanged.ghul"

    echo '[1, 2, 3] |> Ghul.Pipes.sum()' > "$work/good.ghul"
    echo 'not_declared()' > "$work/bad.ghul"

    for name in good bad; do
        printf '%s\n' --target llvm --cell-link 0 --llvm-output "$work/$name.ll" --llvm-no-link \
            -o "$work/$name.out" "@$work/libraries.rsp" "$work/$name.ghul" > "$work/$name.rsp"
    done

    mkfifo "$work/requests" "$work/replies"
    "${compiler[@]}" --fork-server --target llvm --cell-link 0 --llvm-no-link -o "$work/server.out" \
        "@$work/libraries.rsp" < "$work/requests" 2> "$work/replies" > /dev/null &
    pid=$!
    exec 3> "$work/requests" 4< "$work/replies"

    for step in good bad changed restored; do
        doing "building the $step cell"

        case "$step" in
            changed) echo "// changed" >> "$source" ;;
            restored) cp "$work/unchanged.ghul" "$source" ;;
        esac

        if [ "$step" = bad ]; then echo "$work/bad.rsp" >&3; else echo "$work/good.rsp" >&3; fi

        while read -r last <&4; do
            if [[ "$last" == *"build-done "* ]]; then
                statuses="$statuses ${last##* }"
                break
            fi
        done
    done

    echo quit >&3
    last="$(tail -1 <&4)"
    exec 3>&- 4<&-
    wait "$pid"

    if [ "$statuses" != " 0 1 0 0" ] || [[ "$last" != *"fork-server served 3 cold 1" ]]; then
        echo "FAILED: fork server: builds ended$statuses, then ${last:1}" >&2
        return 1
    fi

    echo "ok: fork server"
}

# Builds a program that turns reflection on, with @@rtti(), through a fork
# server that has already left library functions out. Reflection needs them, so
# the build has to be made cold from the start, not found wanting at its end.
check_fork_server_reflects() {
    local work="$scratch/reflects"
    mkdir -p "$work"

    printf '%s\n' '@@rtti()' 'IO.Std.write_line("reflects")' > "$work/reflects.ghul"
    printf '%s\n' --target llvm --reached-library-bodies --llvm-output "$work/reflects.ll" --llvm-no-link \
        -o "$work/reflects.out" "@$scratch/libraries.rsp" "$work/reflects.ghul" > "$work/reflects.rsp"

    doing "building the program"
    echo "$work/reflects.rsp" | "${compiler[@]}" --fork-server --target llvm --reached-library-bodies --llvm-no-link \
        -o "$work/server.out" "@$scratch/libraries.rsp" > "$work/server.log" 2>&1

    if ! grep -q "build-done 0" "$work/server.log" || grep -q "unreached-body-needed" "$work/server.log"; then
        echo "FAILED: fork server: a program with @@rtti()" >&2
        tail -20 "$work/server.log" | sed 's/^/    /' >&2
        return 1
    fi

    echo "ok: fork server, a program with @@rtti()"
}

failures=0

if [ ${#scenarios[@]} -eq 0 ]; then
    if [[ "${compiler[0]}" != dotnet ]] && ! within_limit "fork server" check_fork_server_recovers; then
        failures=1
    fi

    if [[ "${compiler[0]}" != dotnet ]] && ! within_limit "fork server with rtti" check_fork_server_reflects; then
        failures=$((failures + 1))
    fi

    for dir in "$root"/cell-tests/*/; do
        scenarios+=("$(basename "$dir")")
    done
fi

# Builds the cells of one scenario, loads them and compares what they print. Runs
# in a process of its own.
check_scenario() {
    local scenario="$1"
    dir="$root/cell-tests/$scenario"
    work="$scratch/$scenario"
    mkdir -p "$work"

    cells=()
    loaded=()
    objects=()
    built=true
    flags=()

    if [ -f "$dir/flags" ]; then
        read -ra flags < "$dir/flags"
    fi

    for library in "$dir"/library-sources/*/; do
        [ -d "$library" ] && flags+=(--library-source "$(basename "$library")@1.0.0=${library%/}" "$library"*.ghul)
    done

    for source in $(cells_of "$dir"); do
        name="$(basename "$source" .ghul)"
        named=()
        files=("$source")

        if [ -d "$source" ]; then
            named=(--cell-name "$name")
            files=("$source"/*.ghul)

            if [ -f "$source/flags" ]; then
                read -ra own < "$source/flags"
                named+=("${own[@]}")
            fi
        fi

        printf '%s\n' --target llvm "${flags[@]}" --cell-link ${#cells[@]} "${named[@]}" \
            --llvm-output "$work/$name.ll" --llvm-no-link -o "$work/$name.out" \
            "@$scratch/libraries.rsp" "${cells[@]}" "${files[@]}" > "$work/$name.rsp"

        doing "building $name"
        compiled=true
        "${compiler[@]}" "@$work/$name.rsp" > "$work/$name.compile" 2>&1 || compiled=false

        if ! $compiled && [ -f "$dir/diagnostics.expected" ]; then
            continue
        fi

        if ! $compiled \
            || ! "$tool" --emit=cell -O0 "$work/$name.ll" -o "$work/$name.so" > "$work/$name.emit" 2>&1; then
            echo "FAILED: $scenario: $name did not build" >&2
            cat "$work/$name.compile" "$work/$name.emit" 2>/dev/null | head -20 | sed 's/^/    /' >&2
            built=false
            break
        fi

        objects+=("$work/$name.so")
        loaded+=("$source")
        [ -d "$source" ] || cells+=("$source")
    done

    if ! $built; then
        return 1
    fi

    if [ -f "$dir/diagnostics.expected" ]; then
        for source in $(cells_of "$dir"); do
            grep -E ': (error|warn): ' "$work/$(basename "$source" .ghul).compile" | grep "^$dir/" | sed "s#$dir/##g"
        done > "$work/diagnostics.out"

        if [ -n "${GHUL_CELLS_CAPTURE:-}" ]; then
            cp "$work/diagnostics.out" "$dir/diagnostics.expected"
        fi

        if ! diff -u "$dir/diagnostics.expected" "$work/diagnostics.out" > "$work/diagnostics.diff"; then
            echo "FAILED: $scenario: diagnostics" >&2
            cat "$work/diagnostics.diff" >&2
            return 1
        fi
    fi

    if [ -f "$dir/types.expected" ]; then
        for source in "${loaded[@]}"; do
            name="$(basename "$source" .ghul)"
            # The parameters in the report have types too. Only the cell's own follows a list.
            echo "$name $(sed -nE "s/.*\{\"cell\":\"$name\"//; s/\{\"cell\":.*//; s/.*\],\"type\":\"(([^\"\\\\]|\\\\.)*)\".*/\1/p" "$work/$name.cells.json")" | sed 's/ $//'
        done > "$work/types.out"

        if ! diff -u "$dir/types.expected" "$work/types.out" > "$work/types.diff"; then
            echo "FAILED: $scenario: types" >&2
            cat "$work/types.diff" >&2
            return 1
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
            return 1
        fi
    fi

    doing "running the cells"
    "$host" "${objects[@]}" > "$work/run.out" 2> "$work/run.err"
    status=$?

    if [ -n "${GHUL_CELLS_CAPTURE:-}" ] && [ "$status" -eq 0 ]; then
        cp "$work/run.out" "$dir/run.expected"
    fi

    if [ "$status" -ne 0 ] || ! diff -u "$dir/run.expected" "$work/run.out" > "$work/run.diff"; then
        echo "FAILED: $scenario: exited $status" >&2
        cat "$work/run.diff" "$work/run.err" 2>/dev/null | head -40 >&2
        return 1
    elif [[ "${compiler[0]}" != dotnet ]] && ! check_fork_server "$work" "${loaded[@]}"; then
        echo "FAILED: $scenario: a fork server builds the cells differently" >&2
        return 1
    else
        echo "ok: $scenario"
    fi
}

# Each scenario has a directory of its own, so several run at once. What each
# one says is shown in the order of the scenarios.
jobs="${GHUL_CELLS_JOBS:-$(( $(nproc) < 4 ? $(nproc) : 4 ))}"

for scenario in "${scenarios[@]}"; do
    while [ "$(jobs -pr | wc -l)" -ge "$jobs" ]; do
        wait -n || true
    done

    { within_limit "$scenario" check_scenario "$scenario" > "$scratch/$scenario.log" 2>&1 && touch "$scratch/$scenario.passed"; } &
done

wait

for scenario in "${scenarios[@]}"; do
    cat "$scratch/$scenario.log"
    [ -e "$scratch/$scenario.passed" ] || failures=$((failures + 1))
done

[ "$failures" -eq 0 ]

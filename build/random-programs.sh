#!/usr/bin/env bash
#
# random-programs.sh - build random programs for native with and without
# optimization, and check that both print the same.
#
# Usage: build/random-programs.sh <first seed> <count> <directory>
#
# tools/inference-fuzz writes the programs; a seed always gives the same one.
# A program the compiler rejects is left out, since the generator can write one
# that isn't valid ghūl. Every other program has to print the same when it is
# optimized as it does unoptimized. One that doesn't is first run unoptimized
# again, and is reported as unsteady if that differs too.
#
# For each program that differs, <directory>/<seed>/ holds test.ghul and what
# it printed: unoptimized.out and optimized.out.
#
# Needs .NET to run the generator, ghul-llvm on the PATH, the native compiler in
# hosts/llvm/ghul, the runtime's source in libraries/ghul-runtime, and GHUL_TEST
# naming the ghul-test to run.
#
# Exit status: 0 if none differs, 1 if any does.

set -euo pipefail

if [ $# -ne 3 ]; then
    echo "usage: build/random-programs.sh <first seed> <count> <directory>" >&2
    exit 2
fi

first=$1
count=$2
kept=$3
root=$(cd "$(dirname "$0")/.." && pwd)
cd "$root"

: "${GHUL_TEST:?names the ghul-test to run}"

mkdir -p "$kept"
kept=$(cd "$kept" && pwd)

work=$(mktemp -d "$root/random-programs.XXXXXX")
trap 'rm -rf "$work"' EXIT

dotnet run --project tools/inference-fuzz -- generate "$work/generated" --start "$first" --count "$count" --statements 14 | tail -n 1

tests=$work/tests

for program in "$work"/generated/*/; do
    seed=$(basename "$program")
    mkdir -p "$tests/$seed"
    cp "$program/test.ghul" "$tests/$seed/"
    echo '{}' > "$tests/$seed/test.json"
    # So that every program fails the first run and leaves what it printed.
    echo 'not run yet' > "$tests/$seed/run.expected"
done

# Runs every program left in $tests, which has to be $3 of them.
run() {
    "$GHUL_TEST" --config "$1" "${tests#"$root"/}" > "$work/$2.log" 2>&1 || true

    echo -n "$2: "

    if ! grep -E "(^|[^0-9])$3 ran:" "$work/$2.log"; then
        echo "ghul-test didn't run all $3 programs:" >&2
        tail -n 40 "$work/$2.log" >&2
        exit 1
    fi
}

# Where ghul-test leaves what a test that failed printed, the compiler's
# warnings and a file named failed. It leaves none of them for a test that passed.
output_of() {
    echo "$tests/$1/.targets/llvm/$1"
}

run ci-native-all unoptimized "$count"

compared=0
rejected=()

for program in "$tests"/*/; do
    seed=$(basename "$program")
    output=$(output_of "$seed")

    if [ ! -f "$output/run.out" ]; then
        rejected+=("$seed")
        rm -rf "$program"
        continue
    fi

    cp "$output/run.out" "$program/run.expected"
    [ ! -s "$output/warn.sort" ] || cp "$output/warn.sort" "$program/warn.expected"
    compared=$((compared + 1))
done

echo "$compared programs to compare; the compiler rejected ${#rejected[@]}${rejected[*]:+: seeds ${rejected[*]}}"

# A compiler that rejects most of them would leave nothing to compare.
if [ $((compared * 10)) -lt $((count * 9)) ]; then
    echo "::error::only $compared of $count random programs could be built"
    exit 1
fi

run host-llvm-all optimized "$compared"

different=()

for program in "$tests"/*/; do
    seed=$(basename "$program")
    output=$(output_of "$seed")

    if [ ! -e "$output/failed" ]; then
        rm -rf "$program"
        continue
    fi

    different+=("$seed")
    mkdir -p "$kept/$seed"
    cp "$program/test.ghul" "$kept/$seed/"
    cp "$program/run.expected" "$kept/$seed/unoptimized.out"

    if [ -f "$output/run.out" ]; then
        cp "$output/run.out" "$kept/$seed/optimized.out"
    else
        cat "$output/compiler.out" > "$kept/$seed/optimized.out" 2>/dev/null || echo "no output" > "$kept/$seed/optimized.out"
    fi
done

if [ ${#different[@]} -eq 0 ]; then
    echo "all $compared print the same"
    exit 0
fi

run ci-native-all again "${#different[@]}"

for seed in "${different[@]}"; do
    if [ ! -e "$(output_of "$seed")/failed" ]; then
        echo "::error::random program $seed prints something else when it is optimized"
    else
        echo "::error::random program $seed is unsteady: two unoptimized runs print different things"
    fi

    diff -a "$kept/$seed/unoptimized.out" "$kept/$seed/optimized.out" | head -n 20 || true
done

echo "To write one of these programs again: dotnet run --project tools/inference-fuzz -- generate <directory> --start <seed> --count 1 --statements 14"
exit 1

#!/usr/bin/env bash
#
# native-gate.sh - build the compiler for llvm from the released native
# compiler and run the tests that need no .NET, as CI's llvm jobs run them.
#
# Usage: build/native-gate.sh [--stage-1] [--keep] [--start-at <N>]
#
#   --stage-1        stop the build at stage 1 and test that: right when the
#                    change is to tests or documentation only, since stage 2
#                    then builds the same compiler again
#   --keep           keep the work directory, which is otherwise removed when
#                    every step passes
#   --start-at <N>   skip the steps before N (steps 1 and 2, which find the
#                    tools, always run); the build (step 4) still has to
#                    have run in this checkout, as the later steps test the
#                    compiler it installed in hosts/llvm/
#
# The steps:
#   1. ghul-llvm: GHUL_LLVM, else the one on the PATH, else the newest
#      release, fetched
#   2. the libraries: ghul-runtime and ghul-testing from GHUL_RUNTIME and
#      GHUL_TESTING, else libraries/<name>, ../<name> or ../../../<name>, as
#      the test configurations look for the runtime; where there is none,
#      the newest release is cloned into libraries/
#   3. stage 0: GHUL_STAGE_0, else the native compiler released with the
#      newest ghul release, fetched and checked against its sha256
#   4. the build: stage 0 builds this source (stage 1), stage 1 builds it
#      again (stage 2), and where the two differ stage 2 builds stage 3,
#      which must be identical to it (build/llvm-lineage.sh). The compiler
#      tested is installed in hosts/llvm/ghul
#   5. the compiler built for wasm by the compiler tested, as the first pass
#      of CI's wasm bootstrap (build/wasm-bootstrap.sh --pass-1): source
#      only that target compiles fails here rather than in CI
#   6. the unit tests, on the ghul-testing runner
#   7. the WebAssembly, LLVM and x86-64 libraries' unit tests, on the ghul-testing
#      runner
#   8. the analysis tests, their client built for llvm, against the compiler
#      tested as the analyser, reading the runtime from its sources
#   9. the WebAssembly module matrix, validated by Node
#  10. the integration tests, as CI's llvm shards run them: the objects they
#      link, then ci-native and ci-native-all, with ghul-test from
#      GHUL_TEST, else its Native AOT release, fetched
#  11. the formatter round trip
#  12. the objects that C and C++ programs link, with each of gcc, clang and
#      g++ that this machine has; SKIP in the table where it has none
#  13. the scenarios in cell-tests, built through LLVM and loaded into the cell
#      host from the newest ghul-llvm release, fetched
#
# Downloads are cached under ${XDG_CACHE_HOME:-~/.cache}/ghul-native-gate.
# Needs git, curl and Node.js 24.23 or later (for the WebAssembly tests); no
# .NET, and a C compiler only for step 12. The .NET-only suites (the .NET bootstrap, the
# dotnet-only integration tests, the cross-assembly tests,
# and the analysis tests whose fixtures are .NET assemblies) are left to CI.

set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root"

stage_1_only=""
keep=""
start_at=1

while [ $# -gt 0 ]; do
    case "$1" in
        --stage-1) stage_1_only=1 ;;
        --keep) keep=1 ;;
        --start-at) shift; start_at="$1" ;;
        -h | --help)
            sed -n '2,/^set -euo/p' "$0" | sed '$d; s/^# \{0,1\}//'
            exit 0
            ;;
        *) echo "native-gate: unknown argument $1" >&2; exit 2 ;;
    esac
    shift
done

cache="${XDG_CACHE_HOME:-$HOME/.cache}/ghul-native-gate"
mkdir -p "$cache"

case "$(uname -m)" in
    x86_64 | amd64) triple=x86_64-unknown-linux-musl ;;
    aarch64 | arm64) triple=aarch64-unknown-linux-musl ;;
    *) echo "native-gate: the native compiler is not released for $(uname -m)" >&2; exit 1 ;;
esac

for tool in git curl node; do
    if ! command -v "$tool" > /dev/null 2>&1; then
        echo "native-gate: $tool is not on the PATH" >&2
        exit 1
    fi
done

work="$(mktemp -d "${TMPDIR:-/tmp}/ghul-native-gate.XXXXXX")"
summary=()
started=$(date +%s)

finish() {
    local status=$?
    echo
    if [ "$status" -eq 0 ]; then
        echo "=== native gate: PASS ($(( $(date +%s) - started ))s) ==="
    else
        echo "=== native gate: FAIL ($(( $(date +%s) - started ))s) ==="
    fi
    local line
    for line in "${summary[@]}"; do
        echo "$line"
    done
    if [ "$status" -eq 0 ] && [ -z "$keep" ]; then
        rm -rf "$work"
    else
        echo "work directory: $work"
    fi
}
trap finish EXIT

# Without these a killed gate would report the status of the last command that
# finished, usually PASS.
trap 'exit 143' TERM
trap 'exit 130' INT

# What a step's function returns when this machine lacks what it needs. The
# table then shows the step as skipped, and the gate goes on.
skipped=77

# A step's function runs as part of an || list, where set -e is off, so
# each command in one that can fail returns its status itself.
step() {
    local n=$1 name=$2
    shift 2
    if [ "$n" -lt "$start_at" ]; then
        summary+=("$(printf '  [SKIP %2d] %s' "$n" "$name")")
        return 0
    fi
    echo
    echo "=== Step $n: $name ==="
    local start status=0
    start=$(date +%s)
    "$@" || status=$?
    local elapsed=$(( $(date +%s) - start ))
    if [ "$status" -eq 0 ]; then
        summary+=("$(printf '  [OK  %2d] %-28s %4ds' "$n" "$name" "$elapsed")")
    elif [ "$status" -eq "$skipped" ]; then
        summary+=("$(printf '  [SKIP %2d] %-28s this machine lacks what it needs' "$n" "$name")")
    else
        summary+=("$(printf '  [FAIL %2d] %-28s %4ds (status %d)' "$n" "$name" "$elapsed" "$status")")
        return "$status"
    fi
}

# Retried where GitHub answers with an error or the connection drops.
fetch() {
    curl -fsSL --retry 5 --retry-all-errors --retry-delay 5 --connect-timeout 30 "$@"
}

use_ghul_llvm() {
    if [ -z "${GHUL_LLVM:-}" ]; then
        if command -v ghul-llvm > /dev/null 2>&1; then
            GHUL_LLVM="$(command -v ghul-llvm)"
        else
            local tag
            tag="$(build/library-tag.sh ghul-llvm)" || return 1
            GHUL_LLVM="$cache/ghul-llvm/$tag/ghul-llvm-$triple/bin/ghul-llvm"
            if [ ! -x "$GHUL_LLVM" ]; then
                rm -rf "$cache/ghul-llvm/$tag"
                build/ghul-llvm.sh "$cache/ghul-llvm/$tag" "$tag" > /dev/null
            fi
        fi
    fi
    export GHUL_LLVM
    PATH="$(dirname "$GHUL_LLVM"):$PATH"
    export PATH
    echo "ghul-llvm: $GHUL_LLVM"
}

# The checkout of a library: the variable that names it, else where the
# test configurations look, else its newest release cloned into libraries/.
library() {
    local name=$1 variable=$2
    local named="${!variable:-}"
    if [ -n "$named" ]; then
        (cd "$named" && pwd)
        return 0
    fi
    local candidate
    for candidate in "libraries/$name" "../$name" "../../../$name"; do
        if [ -f "$candidate/VERSION" ]; then
            (cd "$candidate" && pwd)
            return 0
        fi
    done
    local tag
    tag="$(build/library-tag.sh "$name")" || return 1
    echo "cloning $name $tag into libraries/$name" >&2
    git clone --quiet --depth 1 --branch "$tag" "https://github.com/ghul-lang/$name" "libraries/$name" >&2
    (cd "libraries/$name" && pwd)
}

use_libraries() {
    GHUL_RUNTIME="$(library ghul-runtime GHUL_RUNTIME)"
    GHUL_TESTING="$(library ghul-testing GHUL_TESTING)"
    export GHUL_RUNTIME GHUL_TESTING
    echo "ghul-runtime: $GHUL_RUNTIME ($(tr -d '[:space:]' < "$GHUL_RUNTIME/VERSION"))"
    echo "ghul-testing: $GHUL_TESTING ($(tr -d '[:space:]' < "$GHUL_TESTING/VERSION"))"
}

use_stage_0() {
    if [ -z "${GHUL_STAGE_0:-}" ]; then
        local tag archive directory
        tag="$(build/library-tag.sh ghul)" || return 1
        archive="ghul-compiler-llvm-$triple.tar.gz"
        directory="$cache/stage-0/$tag"
        GHUL_STAGE_0="$directory/ghul-compiler/ghul-compiler"
        if [ ! -x "$GHUL_STAGE_0" ]; then
            rm -rf "$directory"
            mkdir -p "$directory"
            local url="https://github.com/ghul-lang/ghul/releases/download/$tag/$archive"
            if ! fetch -o "$directory/$archive" "$url" || ! fetch -o "$directory/$archive.sha256" "$url.sha256"; then
                echo "native-gate: release $tag carries no native compiler for $triple yet; set GHUL_STAGE_0 to another" >&2
                rm -rf "$directory"
                return 1
            fi
            (cd "$directory" && sha256sum --check --quiet "$archive.sha256" && tar -xzf "$archive" && rm "$archive" "$archive.sha256") || return 1
        fi
    fi
    echo "stage 0: $GHUL_STAGE_0, $("$GHUL_STAGE_0")"
}

build_compiler() {
    local lineage="$work/lineage" tested
    if [ -n "$stage_1_only" ]; then
        build/llvm-self-sources.sh "$lineage" "$GHUL_RUNTIME" || return 1
        build/llvm-build-pass.sh "$lineage" stage-1 "$GHUL_STAGE_0" || return 1
        tested="$lineage/stage-1/ghul"
        echo "testing stage 1 (--stage-1)"
    else
        build/llvm-lineage.sh stage-2 "$lineage" "$GHUL_STAGE_0" "$GHUL_RUNTIME" || return 1
        build/llvm-lineage.sh fixed-point "$lineage" "$GHUL_RUNTIME" || return 1
        tested="$lineage/stage-2/ghul"
    fi
    mkdir -p hosts/llvm
    cp "$tested" hosts/llvm/ghul || return 1
    echo "installed in hosts/llvm/ghul: $(hosts/llvm/ghul)"
}

tested_compiler() {
    if [ ! -x hosts/llvm/ghul ]; then
        echo "native-gate: there is no compiler in hosts/llvm/; run from step 4, which builds it" >&2
        return 1
    fi
    echo "$root/hosts/llvm/ghul"
}

unit_tests() {
    local compiler
    compiler="$(tested_compiler)" || return 1
    build/llvm-self-sources.sh "$work/unit" "$GHUL_RUNTIME" || return 1
    build/llvm-unit-tests.sh "$work/unit" "$GHUL_TESTING" "$compiler"
}

library_tests() {
    local compiler
    compiler="$(tested_compiler)" || return 1
    build/llvm-self-sources.sh "$work/libraries" "$GHUL_RUNTIME" || return 1
    build/llvm-library-tests.sh "$work/libraries" "$GHUL_TESTING" "$compiler"
}

analysis_tests() {
    local compiler
    compiler="$(tested_compiler)" || return 1
    build/llvm-self-sources.sh "$work/analysis" "$GHUL_RUNTIME" || return 1
    build/llvm-analysis-tests.sh "$work/analysis" "$GHUL_TESTING" "$compiler" "$compiler"
}

wasm_build() {
    WASM_BOOTSTRAP_DIR="$work/wasm" build/wasm-bootstrap.sh --pass-1 "$(tested_compiler)" "$GHUL_RUNTIME"
}

engine_check() {
    GHUL_COMPILER="$(tested_compiler)" WASM_ENGINES=node wasm/tests/engine-check.sh "$work/wasm-matrix"
}

integration_tests() {
    tested_compiler > /dev/null || return 1
    if [ -z "${GHUL_TEST:-}" ]; then
        GHUL_TEST="$(build/fetch-ghul-test.sh "$cache/ghul-test")" || return 1
    fi
    echo "ghul-test: $GHUL_TEST"
    build/llvm-test-objects.sh || return 1
    "$GHUL_TEST" --config ci-native integration-tests || return 1
    "$GHUL_TEST" --config ci-native-all integration-tests
}

format_round_trip() {
    GHUL_COMPILER="$(tested_compiler)" build/format-round-trip.sh
}

object_tests() {
    local compiler
    compiler="$(tested_compiler)" || return 1
    if ! command -v gcc > /dev/null 2>&1 && ! command -v clang > /dev/null 2>&1; then
        echo "skipped: neither gcc nor clang is on the PATH"
        return "$skipped"
    fi
    build/llvm-objects.sh "$compiler"
}

cell_scenarios() {
    local compiler tag host
    compiler="$(tested_compiler)" || return 1
    tag="$(build/library-tag.sh ghul-llvm)" || return 1
    host="$cache/host/$tag/ghul-llvm-host-${triple%-musl}-gnu"
    if [ ! -x "$host/bin/ghul-host" ]; then
        build/ghul-llvm-host.sh "$cache/host/$tag" > /dev/null || return 1
    fi
    build/llvm-cells.sh "$compiler" "$(cd "$(dirname "$GHUL_LLVM")/.." && pwd)" "$host"
}

echo "=== Steps 1 and 2: ghul-llvm and the libraries ==="
use_ghul_llvm
use_libraries

step 3 "stage 0" use_stage_0
step 4 "build the compiler" build_compiler
step 5 "build the compiler for wasm" wasm_build
step 6 "unit tests" unit_tests
step 7 "library tests" library_tests
step 8 "analysis tests" analysis_tests
step 9 "WebAssembly engine check" engine_check
step 10 "integration tests" integration_tests
step 11 "format round trip" format_round_trip
step 12 "object tests" object_tests
step 13 "cell scenarios" cell_scenarios

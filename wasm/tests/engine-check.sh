#!/usr/bin/env bash
#
# engine-check.sh — hand every module of the matrix to real engines.
#
# The suite pins bytes; this script is the other half of the matrix's job,
# asking whether the bytes are the ones an engine accepts. It writes each
# module to a file, then validates every file against each engine it can
# find.
#
# Engines, each run when it is on the PATH:
#   node     - WebAssembly.validate
#   wasmtime - `compile` with exceptions and gc enabled
#
# An engine that is not on the PATH is skipped, unless WASM_ENGINES names
# it: WASM_ENGINES=node (or "node wasmtime") makes a missing engine an
# error. Finding no engine at all is always an error, since a run that
# checks nothing would otherwise pass.
#
# The matrix is written by one of two routes:
#   native - where GHUL_COMPILER names a native compiler, a small program is
#            built for llvm from the library's sources and matrix.ghul, with
#            the runtime library in GHUL_RUNTIME (default:
#            libraries/ghul-runtime) and the ghul-llvm on the PATH or in
#            GHUL_LLVM. Needs no .NET.
#   .NET   - otherwise, a throwaway test in the wasm-tests project, run with
#            `dotnet run`.
#
# Usage: wasm/tests/engine-check.sh [output-dir]
#        (default: a fresh directory under /tmp)
#
# Exits nonzero if an engine is missing, or if any module is rejected by
# any engine present.

set -uo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
out="${1:-$(mktemp -d /tmp/wasm-matrix.XXXXXX)}"
mkdir -p "$out"

root="$(cd "$here/../.." && pwd)"

missing=0
for engine in ${WASM_ENGINES:-}; do
    if ! command -v "$engine" >/dev/null 2>&1; then
        echo "engine-check: $engine is required by WASM_ENGINES and is not on the PATH" >&2
        missing=1
    fi
done
[ "$missing" -eq 0 ] || exit 1

if ! command -v node >/dev/null 2>&1 && ! command -v wasmtime >/dev/null 2>&1; then
    echo "engine-check: no engine found; install node or wasmtime" >&2
    exit 1
fi

if [ -z "${GHUL_COMPILER:-}" ] && ! command -v dotnet >/dev/null 2>&1; then
    echo "engine-check: there is no dotnet; set GHUL_COMPILER to a native compiler to write the matrix without .NET" >&2
    exit 1
fi

# Writes every module of the matrix into the directory it is given.
dump_program() {
    cat <<'GHUL'
use Wasm.BINARY_WRITER
use Wasm.Tests.MODULE_MATRIX

entry(args: string[]) -> int is
    for name in MODULE_MATRIX.names() do
        let bytes = BINARY_WRITER().write(MODULE_MATRIX.by_name(name))

        IO.File.write_all_bytes("{args[0]}/{name}.wasm", bytes)
    od

    return 0
si
GHUL
}

# The same, as a test in the wasm-tests project, run on .NET.
dump_test() {
    cat <<'GHUL'
namespace Wasm.UnitTests is
    use Wasm.BINARY_WRITER
    use Wasm.Tests.MODULE_MATRIX

    // Written and removed by engine-check.sh; it exists only to dump the
    // matrix where the engines can reach it.
    class ENGINE_DUMP_TESTS is
        init() is si

        @test()
        write__every_module() is
            for name in MODULE_MATRIX.names() do
                let bytes = BINARY_WRITER().write(MODULE_MATRIX.by_name(name))

                let dir = System.Environment.get_environment_variable("WASM_MATRIX_DIR")

                IO.File.write_all_bytes("{dir ?? "/tmp/wasm-matrix"}/{name}.wasm", bytes)
            od
        si
    si
si
GHUL
}

write_native() {
    local runtime build
    runtime="$(cd "${GHUL_RUNTIME:-$root/libraries/ghul-runtime}" && pwd)" || return 1
    build="$(mktemp -d)"
    dump_program > "$build/dump.ghul"

    {
        echo --library-source
        echo "ghul-runtime@$(tr -d '[:space:]' < "$runtime/VERSION")=$runtime"
        find "$runtime/ghul-core/src" "$runtime/ghul-runtime/src" -name '*.ghul' | sort
        find "$root/wasm/src" -name '*.ghul' | sort
        echo "$here/matrix.ghul"
        echo "$build/dump.ghul"
    } > "$build/sources.rsp"

    if ! $GHUL_COMPILER --target llvm --underscore-access legacy -o "$build/dump" @"$build/sources.rsp" > "$build/build.log" 2>&1; then
        grep -v ': warn: ' "$build/build.log" >&2
        echo "engine-check: the program that writes the matrix did not build" >&2
        rm -rf "$build"
        return 1
    fi

    "$build/dump" "$out"
    local status=$?
    rm -rf "$build"
    return $status
}

dump="$here/_engine_dump.ghul"
cleanup() { rm -f "$dump"; }
trap cleanup EXIT

write_dotnet() {
    dump_test > "$dump"
    WASM_MATRIX_DIR="$out" dotnet run --project "$here/wasm-tests.ghulproj" -v q \
        -- --filter '*.ENGINE_DUMP_TESTS.*' >/dev/null 2>&1
}

echo "writing the matrix to $out"
if [ -n "${GHUL_COMPILER:-}" ]; then
    write_native
else
    write_dotnet
fi

count=$(ls "$out"/*.wasm 2>/dev/null | wc -l)
if [ "$count" -eq 0 ]; then
    echo "engine-check: no modules were written" >&2
    exit 1
fi

failures=0

check_node() {
    command -v node >/dev/null 2>&1 || return 0
    local engine="node"
    for f in "$out"/*.wasm; do
        local name; name="$(basename "$f" .wasm)"
        if node -e 'process.exit(WebAssembly.validate(require("fs").readFileSync(process.argv[1])) ? 0 : 1)' "$f"; then
            echo "  $engine  ok       $name"
        else
            echo "  $engine  REJECT   $name"
            failures=$((failures + 1))
        fi
    done
}

check_wasmtime() {
    local wasmtime; wasmtime="$(command -v wasmtime || true)"
    [ -n "$wasmtime" ] || return 0
    local engine="wasmtime"
    for f in "$out"/*.wasm; do
        local name; name="$(basename "$f" .wasm)"
        if "$wasmtime" compile -W exceptions -W gc -o /dev/null "$f" >/dev/null 2>&1; then
            echo "  $engine  ok       $name"
        else
            echo "  $engine  REJECT   $name"
            failures=$((failures + 1))
        fi
    done
}

check_node
check_wasmtime

echo
echo "$count modules, $failures rejection(s)"
[ "$failures" -eq 0 ]

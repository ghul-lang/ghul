#!/usr/bin/env bash
#
# rebuilt-runtime-tests.sh - run the .NET and cross-assembly tests with a
# runtime that a published compiler has built. Every other run tests a compiler
# with a released runtime, which an older compiler built, so it doesn't test
# what the compiler writes into a library.
#
# Usage: build/rebuilt-runtime-tests.sh <ghul-runtime checkout> <compiler version> [.NET|cross-assembly]
#
# Without the last argument it runs both suites. The checkout's tool manifest
# is left naming the compiler. This repository's manifest and package versions
# are put back at the end. Packages go in rebuilt-runtime/, not in the shared
# NuGet cache, where other projects would find the rebuilt runtime. Needs .NET.
#
# Exit status: 0 if every test passes, 1 if any fails.

set -euo pipefail

if [ $# -lt 2 ] || [ $# -gt 3 ]; then
    echo "usage: build/rebuilt-runtime-tests.sh <ghul-runtime checkout> <compiler version> [.NET|cross-assembly]" >&2
    exit 2
fi

checkout=$(cd "$1" && pwd)
compiler=${2#v}
suites=${3:-.NET cross-assembly}
cd "$(dirname "$0")/.."

work=$PWD/rebuilt-runtime
mkdir -p "$work"
export NUGET_PACKAGES=$work/packages

# Higher than any release, so that no project prefers a released runtime.
version=999.0.0
rm -rf "$NUGET_PACKAGES/ghul.runtime/$version"

cp .config/dotnet-tools.json Directory.Packages.props "$work/"
trap 'cp "$work/dotnet-tools.json" .config/; cp "$work/Directory.Packages.props" .' EXIT

build/runtime-package.sh "$checkout" "$compiler" "$version" "$work"

# Where the ci configurations look for a runtime and a compiler, they find the
# rebuilt runtime and the released compiler.
dotnet tool update --local ghul.compiler --version "$compiler" --allow-downgrade
dotnet tool restore
mkdir -p bootstrap-tool
cp -r "$NUGET_PACKAGES/ghul.compiler/$compiler/tools/net10.0/any/." bootstrap-tool/

status=0

for suite in $suites; do
    echo "== $suite tests, compiler $compiler, runtime rebuilt"

    case $suite in
        .NET)
            cp bootstrap-tool/ghul-runtime.dll "$work/released-runtime.dll"
            cp "$work/ghul-runtime.dll" bootstrap-tool/
            dotnet ghul-test --config ci integration-tests || status=1
            # The compiler itself runs on the runtime it was released with.
            cp "$work/released-runtime.dll" bootstrap-tool/ghul-runtime.dll
            ;;
        cross-assembly)
            sed -i -E "s|(Include=\"ghul.runtime\" Version=\")[^\"]*|\1$version|" Directory.Packages.props
            grep -q "\"ghul.runtime\" Version=\"$version\"" Directory.Packages.props
            RestoreAdditionalProjectSources=$work dotnet ghul-test --config ci-cross-assembly cross-assembly-tests || status=1
            ;;
        *)
            echo "no suite named $suite" >&2
            exit 2
            ;;
    esac
done

exit $status

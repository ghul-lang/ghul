#!/usr/bin/env bash
#
# runtime-package.sh - build the ghul.runtime package from a checkout with a
# published compiler, as the runtime's own release would.
#
# Usage: build/runtime-package.sh <ghul-runtime checkout> <compiler version> <package version> <directory>
#
# Writes ghul.runtime.<package version>.nupkg to <directory>, with
# ghul-runtime.dll beside it. The checkout's tool manifest is left naming the
# compiler. Needs .NET.

set -euo pipefail

if [ $# -ne 4 ]; then
    echo "usage: build/runtime-package.sh <ghul-runtime checkout> <compiler version> <package version> <directory>" >&2
    exit 2
fi

compiler=$2
version=$3
mkdir -p "$4"
directory=$(cd "$4" && pwd)

cd "$1"

dotnet tool update --local ghul.compiler --version "$compiler" --allow-downgrade
dotnet tool restore

# An output left by an earlier build would be taken as up to date, since
# changing the compiler changes none of the project's inputs.
dotnet clean ghul-runtime/ghul-runtime.ghulproj --configuration Release --verbosity quiet
dotnet pack ghul-runtime/ghul-runtime.ghulproj --configuration Release -p:CI=true -p:Version="$version" --output "$directory"

unzip -p "$directory/ghul.runtime.$version.nupkg" 'lib/*/ghul-runtime.dll' > "$directory/ghul-runtime.dll"
[ -s "$directory/ghul-runtime.dll" ]

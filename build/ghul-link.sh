#!/usr/bin/env bash
#
# ghul-link.sh - put the source of ghul-link, the linker compiled into the
# compiler, in libraries/ghul-link, and print that directory.
#
# The release is the version of the ghul-link dependency in ghul-project.json,
# and build/ghul-link.commit holds the commit its tag must be.
# Nothing is fetched if that commit is already there, so a build after the
# first one doesn't need the network.
#
# Usage: build/ghul-link.sh

set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
directory="$root/libraries/ghul-link"

version="$(sed -n 's/^ *"ghul-link": {.*"version": "\([0-9][0-9.]*\)".*/\1/p' "$root/ghul-project.json")"

if [ -z "$version" ]; then
    echo "ghul-project.json: no ghul-link dependency with an exact version" >&2
    exit 1
fi

tag="v$version"
read -r commit < "$root/build/ghul-link.commit"

# The commit in a checkout, or nothing if the directory isn't one. Without
# the test, git would report the repository around it.
commit_in() {
    if [ -e "$1/.git" ]; then
        git -C "$1" rev-parse HEAD
    fi
}

is_changed() {
    [ -n "$(git -C "$1" status --porcelain)" ]
}

present="$(commit_in "$directory")"

if [ -n "$present" ] && is_changed "$directory"; then
    if [ "$present" = "$commit" ]; then
        echo "warning: building with the changes in $directory" >&2
        echo "$directory"
        exit 0
    fi

    echo "$directory has changes and isn't $tag; commit them elsewhere or remove it" >&2
    exit 1
fi

if [ "$present" = "$commit" ]; then
    echo "$directory"
    exit 0
fi

mkdir -p "$root/libraries"
fetched="$(mktemp -d "$root/libraries/ghul-link.XXXXXX")"
trap 'rm -rf "$fetched"' EXIT

for attempt in 1 2 3 4 5; do
    if git clone --quiet --depth 1 --branch "$tag" -c advice.detachedHead=false https://github.com/ghul-lang/ghul-link "$fetched/ghul-link" >&2; then
        break
    fi

    rm -rf "$fetched/ghul-link"

    if [ "$attempt" = 5 ]; then
        echo "can't fetch ghul-link $tag" >&2
        exit 1
    fi

    sleep $((attempt * 3))
done

found="$(commit_in "$fetched/ghul-link")"

if [ "$found" != "$commit" ]; then
    echo "ghul-link $tag is $found, not $commit as build/ghul-link.commit has it" >&2
    exit 1
fi

# Another build can have fetched it meanwhile.
if [ "$(commit_in "$directory")" != "$commit" ]; then
    rm -rf "$directory"
    mv -T "$fetched/ghul-link" "$directory" 2>/dev/null || [ "$(commit_in "$directory")" = "$commit" ]
fi

echo "$directory"

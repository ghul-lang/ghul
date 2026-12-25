#!/usr/bin/env bash
#
# compare-diagnostics.sh - list the diagnostics two compilers give differently
# for the same programs.
#
# Usage: build/compare-diagnostics.sh <old> <new> <report> <directory>...
#
# <old> and <new> are directories that each hold a ghul-compiler with the
# ghul-runtime.dll it compiles against beside it. Every directory below a
# <directory> that holds ghūl sources is one program, which is type-checked by
# each. Assemblies in REFERENCES, separated by spaces, are given to both.
#
# Nothing a repository's project files say is used, so a warning it turns off is
# compared as well, and a program that needs more than its own sources gives
# errors, the same from both.
#
# <report> is written as Markdown. The exit status is 0 whatever differs, and 1
# only if the programs couldn't be checked.

set -euo pipefail

# sort and comm have to agree on an order, which they don't in every locale.
export LC_ALL=C.UTF-8

if [ $# -lt 4 ]; then
    echo "usage: build/compare-diagnostics.sh <old> <new> <report> <directory>..." >&2
    exit 2
fi

old=$(cd "$1" && pwd)
new=$(cd "$2" && pwd)
report=$3
shift 3

for compiler in "$old" "$new"; do
    [ -f "$compiler/ghul-compiler" ] && [ -f "$compiler/ghul-runtime.dll" ] \
        || { echo "$compiler doesn't hold a ghul-compiler and a ghul-runtime.dll" >&2; exit 1; }
done

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

for directory in "$@"; do
    [ -d "$directory" ] || { echo "$directory isn't a directory" >&2; exit 1; }
done

find "$@" -name '*.ghul' -not -path '*/.targets/*' -not -path '*/obj/*' -not -path '*/bin/*' -printf '%h\n' \
    | sort -u | awk -v shard="${SHARD:-1/1}" 'BEGIN { split(shard, s, "/") } NR % s[2] == s[1] % s[2]' > "$work/programs"

programs=$(wc -l < "$work/programs")
[ "$programs" -gt 0 ] || { echo "no programs in $*" >&2; exit 1; }

check() {
    local references=()
    local reference

    for reference in ${REFERENCES:-}; do
        references+=(--reference "$reference")
    done

    local output status=0
    output=$(cd "$3" && timeout 120 "$1/ghul-compiler" --type-check "${references[@]}" *.ghul 2>&1) || status=$?

    grep -aE ': (error|warn|info|exception)' <<<"$output" | sort | sed "s|^|$3: |" > "$2" || true

    [ $((${2##*/} % 200)) -ne 0 ] || echo "${2##*/} programs checked" >&2

    # 0 and 1 are a verdict on the program; anything else is a crash or a
    # timeout, which is a difference worth listing in itself.
    [ "$status" -le 1 ] || echo "$3: the compiler ended with status $status" >> "$2"
}
export -f check

for side in old new; do
    mkdir "$work/$side"
    echo "== ${!side}: $programs programs" >&2
    nl -ba -w1 -s' ' "$work/programs" \
        | xargs -P "$(nproc)" -L 1 bash -c 'check "$0" "$1/$2" "$3"' "${!side}" "$work/$side"
    find "$work/$side" -type f -exec cat {} + | sort > "$work/$side.txt"
done

# Every program giving nothing but errors means a compiler that can't run.
clean=$(find "$work/new" -type f -size 0 | wc -l)

if [ "$clean" -eq 0 ]; then
    echo "the new compiler accepted none of the $programs programs:" >&2
    head -n 20 "$work/new.txt" >&2
    exit 1
fi

comm -23 "$work/old.txt" "$work/new.txt" | sed 's/^/- /' > "$work/difference"
comm -13 "$work/old.txt" "$work/new.txt" | sed 's/^/+ /' >> "$work/difference"
sort -k2 -o "$work/difference" "$work/difference"

lines=$(wc -l < "$work/difference")
limit=300

{
    if [ "$lines" -eq 0 ]; then
        echo "No difference in $programs programs."
    else
        echo "$lines diagnostics differ in $programs programs. \`+\` is given only by the new compiler, \`-\` only by the old one."
        echo
        echo '```diff'
        head -n "$limit" "$work/difference"
        echo '```'
        [ "$lines" -le "$limit" ] || echo "The first $limit are shown."
    fi
} > "$report"

cat "$report"

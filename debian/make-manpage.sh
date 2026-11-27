#!/bin/bash
# Build a complete manual page for ruff from the binary itself.
#
# WHY THIS IS NOT JUST help2man. ruff is a dispatcher: "ruff --help" lists ten
# subcommands and documents none of them, so a page generated from that alone
# would tell a reader the names of the things they wanted to look up and
# nothing else. The real documentation lives in "ruff help <command>".
#
# So this asks the binary for each subcommand's help as well, and hands
# help2man a COMMANDS section containing all of it. The page is therefore
# generated end to end from the shipped binary and cannot describe options the
# installed version does not have - which is the whole reason not to write one
# by hand.
#
# Usage: make-manpage.sh <path-to-ruff> <version> <output.1>
set -euo pipefail

binary="${1:?usage: $0 <binary> <version> <output>}"
version="${2:?}"
output="${3:?}"
include="$(mktemp)"
trap 'rm -f "$include"' EXIT

# Roff reads a leading "." or "'" as a request and a backslash as an escape, and
# help output contains all three. "\&" is a zero-width character, so prefixing
# every line with it makes the line safe whatever it starts with, and the
# backslash doubling has to happen first or it would eat the prefix too.
roff_escape() {
    sed -e 's/\\/\\e/g' -e 's/^/\\\&/'
}

{
    printf '[COMMANDS]\n'
    printf 'The documentation for each subcommand below is generated from\n'
    printf '.B ruff help <command>\n'
    printf 'at package build time, so it always matches the installed version.\n'
    # Read the command names out of the binary's own help rather than listing
    # them here, so a new subcommand upstream appears without this script
    # being touched.
    "$binary" --help 2>/dev/null \
        | sed -n '/^Commands:/,/^$/p' \
        | sed -n 's/^  \([a-z][a-z-]*\)  .*/\1/p' \
        | while read -r command; do
            printf '.SS %s\n' "$command"
            printf '.nf\n'
            "$binary" help "$command" 2>/dev/null | roff_escape
            printf '.fi\n'
        done
} > "$include"

help2man --no-info --section=1 \
    --name="an extremely fast Python linter and code formatter" \
    --version-string="$version" \
    --include="$include" \
    "$binary" > "$output"

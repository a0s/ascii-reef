#!/bin/sh
# flags.sh BIN STEM [write]: runs BIN --print-options with no settings file and each line of STEM.args as its flags,
# and holds what it prints to STEM.out; `write` writes STEM.out instead.
set -eu
bin=$1 stem=$2
out=$(mktemp "${TMPDIR:-/tmp}/reef-flags.XXXXXXXX")
trap 'rm -f "$out"' EXIT
while IFS= read -r args; do
    echo "\$ $args" >> "$out"
    # shellcheck disable=SC2086
    "$bin" --settings /nonexistent/ascii-reef.toml --print-options $args >> "$out"
done < "$stem.args"
if [ "${3:-}" = write ]; then cp "$out" "$stem.out"; exit 0; fi
if ! cmp -s "$out" "$stem.out"; then
    diff "$stem.out" "$out" | head -20
    echo "flags: $bin does not make of its flags what it did" >&2
    exit 1
fi

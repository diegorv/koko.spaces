#!/bin/sh
# Runs the one suite a test file declares (SW-42).
#
# Usage: scripts/test-file.sh Tests/<Target>/<Suite>.swift
#
# The module is the folder under Tests/, the suite is the file name. Swift
# Testing treats a filter that matches nothing as a pass, so the file must
# declare a top-level type with the suite's name, or this exits non-zero
# without running anything.
set -eu

if [ "$#" -ne 1 ]; then
    echo "usage: $0 Tests/<Target>/<Suite>.swift" >&2
    exit 2
fi

file=$1
if [ ! -f "$file" ]; then
    echo "error: $file: no such file" >&2
    exit 1
fi

case "$file" in
    Tests/*) relative=${file#Tests/} ;;
    */Tests/*) relative=${file##*/Tests/} ;;
    *)
        echo "error: $file is not under Tests/" >&2
        exit 1
        ;;
esac

module=${relative%%/*}
suite=$(basename "$file" .swift)
if [ "$module" = "$relative" ] || [ -z "$module" ]; then
    echo "error: $file is not inside a test target folder under Tests/" >&2
    exit 1
fi
case "$suite" in
    *?Tests) ;;
    *)
        echo "error: $file: a test file's name must end in Tests (SW-42)" >&2
        exit 1
        ;;
esac

# A top-level declaration starts at column 0, optionally after attributes and modifiers.
declaration="^((@[A-Za-z_]+(\([^)]*\))?|private|fileprivate|internal|package|final)[[:space:]]+)*(struct|class|enum|actor)[[:space:]]+$suite([^A-Za-z0-9_]|\$)"
if ! grep -qE "$declaration" "$file"; then
    echo "error: $file declares no top-level type named $suite; nothing would run (SW-42)" >&2
    exit 1
fi

cd "$(dirname "$0")/.."
exec swift test -j 4 --filter "^$module\.$suite/"

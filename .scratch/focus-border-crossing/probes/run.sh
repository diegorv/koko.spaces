#!/bin/sh
# Builds one border-crossing probe (Issue 00) with kit.swift and runs it: ./run.sh e1 [args].
# `swift file.swift` takes one file only, so the experiment is compiled as main.swift in a build
# folder outside the repo, next to two copies of the binary, probe-T and probe-C: the probe starts
# them as its helper apps, and the names tell them apart in ⌘Tab and the Dock.
# Only builds and runs the probe; the probe itself refuses to start while koko runs.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
name=${1:?usage: run.sh e1|e2|e3|e4|e5|e6|e7|e8}
shift
src=$(find "$here" -maxdepth 1 -name "$name-*.swift")
[ -n "$src" ] || { echo "no probe $name-*.swift in $here" >&2; exit 1; }
out="${TMPDIR:-/tmp}/koko-border-probes/$name"
mkdir -p "$out"
command cp -f "$src" "$out/main.swift"
swiftc -swift-version 5 -o "$out/$name" "$out/main.swift" "$here/kit.swift"
command cp -f "$out/$name" "$out/probe-T"
command cp -f "$out/$name" "$out/probe-C"
exec "$out/$name" "$@"

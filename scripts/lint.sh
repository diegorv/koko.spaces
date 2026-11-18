#!/bin/sh
# The lint half of the typecheck check (SW-31, SW-14):
# 1. swift format lint --strict over the sources and tests;
# 2. the core import fence: KokoCore may not import a UI or system framework.
set -eu

cd "$(dirname "$0")/.."

swift format lint --strict --recursive --parallel Package.swift Sources Tests

forbidden='AppKit|SwiftUI|Cocoa|Carbon|ApplicationServices|ServiceManagement'
# Matches plain, attributed (@testable, @_exported) and scoped (import struct AppKit.X) imports.
pattern="^[[:space:]]*(@[A-Za-z_]+[[:space:]]+)*import[[:space:]]+((typealias|struct|class|enum|protocol|let|var|func)[[:space:]]+)?($forbidden)([.[:space:]]|\$)"

if offending=$(grep -rnE --include='*.swift' "$pattern" Sources/KokoCore); then
    echo "$offending" | while IFS= read -r line; do
        echo "error: ${line%%:*}: KokoCore must not import AppKit, SwiftUI, Cocoa, Carbon, ApplicationServices or ServiceManagement (SW-14): ${line#*:*:}" >&2
    done
    exit 1
fi

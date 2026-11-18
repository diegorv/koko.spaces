#!/bin/sh
# Builds koko.spaces in release mode and assembles an unsigned .app in .build/.
# Prints the app's path on stdout.
set -eu

cd "$(dirname "$0")/.."

# Build output goes to stderr so stdout carries only the path, for install.sh.
swift build -c release --product KokoSpaces >&2
bin_dir=$(swift build -c release --show-bin-path)

app=".build/koko.spaces.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS"
cp "Bundle/Info.plist" "$app/Contents/Info.plist"
cp "$bin_dir/KokoSpaces" "$app/Contents/MacOS/KokoSpaces"
# The arm64 linker signs every binary ad hoc; strip it so the app is truly unsigned.
codesign --remove-signature "$app/Contents/MacOS/KokoSpaces"
plutil -lint "$app/Contents/Info.plist" >/dev/null

echo "$PWD/$app"

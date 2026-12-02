#!/bin/sh
# Builds koko.spaces in release mode and assembles an unsigned .app in .build/,
# with the `koko` command-line tool next to the app's executable and the koko
# Claude Code skill in Contents/Resources/skills/koko.
# Prints the app's path on stdout.
set -eu

cd "$(dirname "$0")/.."

# Progress and timings go to stderr: stdout carries only the app's path.
step() {
    step_label=$1
    step_started=$(date +%s)
    echo "==> $step_label" >&2
}
step_done() {
    echo "    $step_label: $(($(date +%s) - step_started))s" >&2
}

# Pin every value to the same commit, even if HEAD moves during the build.
git_revision=$(git rev-parse HEAD)
git_commit=$(git rev-parse --short=7 "$git_revision")
version=$(scripts/version.sh "$git_revision")
# The build number is the total commit count: macOS wants it to grow even when
# a new major or minor restarts the version's patch.
build=$(git rev-list --count "$git_revision")

# Build output goes to stderr so stdout carries only the path, for install.sh.
step "Building KokoSpaces (release)"
swift build -c release --product KokoSpaces >&2
step_done
step "Building koko (release)"
swift build -c release --product koko >&2
step_done
step "Assembling the app"
bin_dir=$(swift build -c release --show-bin-path)

app=".build/koko.spaces.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS"
cp "Bundle/Info.plist" "$app/Contents/Info.plist"
plutil -replace CFBundleShortVersionString -string "$version" "$app/Contents/Info.plist"
plutil -replace CFBundleVersion -string "$build" "$app/Contents/Info.plist"
plutil -insert KokoGitCommit -string "$git_commit" "$app/Contents/Info.plist"
cp "$bin_dir/KokoSpaces" "$app/Contents/MacOS/KokoSpaces"
cp "$bin_dir/koko" "$app/Contents/MacOS/koko"
# The Claude Code skill ships in the bundle, so it always matches this koko.
# Resources go in before install.sh signs the app: codesign seals them.
mkdir -p "$app/Contents/Resources/skills"
cp -R skills/koko "$app/Contents/Resources/skills/koko"
# actool compiles the Icon Composer file into Assets.car (CFBundleIconName) and
# an AppIcon.icns fallback (CFBundleIconFile). --app-icon must match the .icon
# file name. actool lists every file it wrote even on success, so its log is
# shown only when it fails or warns.
if ! actool_log=$(xcrun actool "$PWD/Bundle/AppIcon.icon" --compile "$PWD/$app/Contents/Resources" \
    --output-format human-readable-text --errors --warnings \
    --output-partial-info-plist /dev/null \
    --app-icon AppIcon --include-all-app-icons --enable-on-demand-resources NO \
    --development-region en --target-device mac --platform macosx \
    --minimum-deployment-target 26.0 2>&1); then
    echo "$actool_log" >&2
    exit 1
fi
case $actool_log in
    *warning*) echo "$actool_log" >&2 ;;
esac
# The arm64 linker signs every binary ad hoc; strip it so the app is truly unsigned.
codesign --remove-signature "$app/Contents/MacOS/KokoSpaces"
codesign --remove-signature "$app/Contents/MacOS/koko"
plutil -lint "$app/Contents/Info.plist" >/dev/null
step_done

echo "$PWD/$app"

#!/bin/sh
# Builds, signs and installs koko.spaces into /Applications, where the nightly
# .dmg puts it too, then relaunches it.
# Links the bundled `koko` command-line tool as ~/.local/bin/koko, and the
# bundled koko skill as ${CLAUDE_CONFIG_DIR:-~/.claude}/skills/koko.
# Run by a human only: it touches the keychain and the Applications folder.
#
# The signing identity is KOKO_SIGN_IDENTITY when set, otherwise the first valid
# "Developer ID Application" identity in the keychain, otherwise the first
# "Apple Development" one. macOS ties the Accessibility grant to the signature:
# a stable identity keeps it across rebuilds, so ad-hoc signing is never used,
# and Developer ID gives the same designated requirement as the nightly builds,
# so switching between a local build and a nightly keeps it as well.
set -eu

cd "$(dirname "$0")/.."

started=$(date +%s)
step() {
    step_label=$1
    step_started=$(date +%s)
    echo "==> $step_label"
}
step_done() {
    echo "    $step_label: $(($(date +%s) - step_started))s"
}

bundle_id="dev.diegorv.koko-spaces"
target_dir="/Applications"
installed="$target_dir/koko.spaces.app"
link_dir="$HOME/.local/bin"
link="$link_dir/koko"

app=$(scripts/bundle.sh)

identity="${KOKO_SIGN_IDENTITY:-}"
if [ -z "$identity" ]; then
    identities=$(security find-identity -v -p codesigning)
    identity=$(printf '%s\n' "$identities" | awk '/"Developer ID Application/ { print $2; exit }')
    if [ -z "$identity" ]; then
        identity=$(printf '%s\n' "$identities" | awk '/"Apple Development/ { print $2; exit }')
    fi
fi
if [ -z "$identity" ]; then
    echo "error: no signing identity. Set KOKO_SIGN_IDENTITY or add a Developer ID Application or Apple Development certificate to the keychain." >&2
    exit 1
fi
if [ "$identity" = "-" ]; then
    echo "error: refusing to sign ad hoc; macOS would drop the Accessibility grant on every build." >&2
    exit 1
fi

step "Signing with $identity"
# Nested code is signed before the app that contains it, or --verify --strict fails.
codesign --force --sign "$identity" "$app/Contents/MacOS/koko"
codesign --force --sign "$identity" "$app"
codesign --verify --strict "$app"
step_done

# The designated requirement is what macOS ties the Accessibility grant to.
if [ -d "$installed" ]; then
    new_requirement=$(codesign -d -r- "$app" 2>/dev/null | sed -n 's/^designated => //p')
    old_requirement=$(codesign -d -r- "$installed" 2>/dev/null | sed -n 's/^designated => //p' || true)
    if [ "$new_requirement" != "$old_requirement" ]; then
        echo "warning: signing identity changed; macOS will ask for Accessibility again" >&2
    fi
fi

# Match only the installed copy: a `swift run` or .build binary has the same
# process name but is not the app being replaced.
running="^$installed/Contents/MacOS/KokoSpaces"
if pgrep -f "$running" >/dev/null; then
    step "Quitting the running koko.spaces"
    osascript -e "tell application id \"$bundle_id\" to quit" || true
    attempts=0
    while pgrep -f "$running" >/dev/null && [ "$attempts" -lt 50 ]; do
        sleep 0.1
        attempts=$((attempts + 1))
    done
    if pgrep -f "$running" >/dev/null; then
        echo "error: $installed did not quit; still running as pid $(pgrep -f "$running" | paste -sd ' ' -)" >&2
        exit 1
    fi
    step_done
fi

step "Installing and launching"
mkdir -p "$target_dir"
rm -rf "$installed"
ditto "$app" "$installed"
open "$installed"
step_done
echo "installed $installed"

mkdir -p "$link_dir"
if [ -e "$link" ] && [ ! -L "$link" ]; then
    echo "warning: $link exists and is not a link; koko is not linked onto PATH" >&2
else
    ln -sf "$installed/Contents/MacOS/koko" "$link"
    echo "linked $link"
fi
case ":$PATH:" in
    *":$link_dir:"*) ;;
    *) echo "warning: $link_dir is not on PATH; add it to run koko" >&2 ;;
esac

# The link follows CLAUDE_CONFIG_DIR as this shell sees it; the printed path
# shows where the skill landed. -n replaces a link to a folder instead of
# making a new link inside it (BSD ln).
skills_dir="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/skills"
skill_link="$skills_dir/koko"
skill_target="$installed/Contents/Resources/skills/koko"
mkdir -p "$skills_dir"
if [ -e "$skill_link" ] && [ ! -L "$skill_link" ]; then
    echo "warning: $skill_link exists and is not a link; the koko skill is not linked" >&2
else
    ln -sfn "$skill_target" "$skill_link"
    echo "linked $skill_link -> $skill_target"
fi

echo "done in $(($(date +%s) - started))s"

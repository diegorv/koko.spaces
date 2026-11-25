#!/bin/sh
# Runs one smoke check against the installed koko.spaces on the real desk.
# These replace most of a release gate's hand checks; the physical ones
# (plugging a display, closing the lid) still need a person, and desk_check
# reports what they left behind.
#
# Usage: scripts/smoke.sh <check> [--lid | main | other]
#   setup        open a Terminal and a Chrome window in one workspace, a Finder window and a single-window app it launches (Spotify, WhatsApp…) in another, keep a third empty, put a Finder window on the second display, and record them in .build/smoke/owned.json
#   desk_check   each display's workspace, every tracked window, and whether any parked window shows
#   parking      parked windows across six arrangements of a second display, and a window parked from the second display stays at its corner (needs displayplacer)
#   race         [main|other] on that display (main by default), an app activation followed at once by a switch: does the desk snap back? (needs "Click wallpaper to reveal desktop: Only in Stage Manager")
#   prompts      [main|other] relaunch koko, then on that display (main by default) name prompt and build panel there, Rename… and Esc, the keyboard after the last send and after a switch to an empty workspace, show all with a minimized window (needs "Click wallpaper to reveal desktop: Only in Stage Manager")
#   zones        on every display, a drag there snaps into both halves and the focus border shows (needs a two-zone layout such as Halves on every display)
#   inset        on every display, a snapped window's top is at the visible frame top plus barTopInset (needs a two-zone layout on every display)
#   unplug       you unplug and replug the second display (--lid: close and open the lid); the desk survives it
#   displays     VS Code, iTerm and Chrome windows dragged onto the other display join its workspace and ones moved there by Accessibility are put back, and a click there then ⌃⌥⌘ and a digit switches only that display, ⌃⌥⌘⇧→ moves the MacBook's workspace to the other display and hides the one there, which ⌃⌥⌘B there brings back, in arrangements A and B (needs displayplacer and "Click wallpaper to reveal desktop: Only in Stage Manager")
#   cli          the installed koko command on the main display: ping, state, switch, an unknown workspace, --dry-run, a stale --if-rev, new, rename, template, send --window, zone --window, delete --yes, with setup's windows and a workspace it creates (run setup first, with HOME shown on the main display; it moves real windows, so run it when the Mac is not in use; settings.json is restored and koko relaunched)
#   teardown     close the windows the smoke opened and quit the apps it launched (owned.json); the owner's own windows and apps stay
#
# Needs: koko running and trusted, Terminal, Google Chrome, iTerm and Visual
# Studio Code installed, three workspaces not shown on another display, one
# of them empty, and the Accessibility permission for the terminal that runs
# this (keys, clicks and drags are synthesized). The
# checks switch workspaces, move the pointer and press keys: run them when
# the Mac is not in use.
set -eu

cd "$(dirname "$0")/.."

if [ "$#" -lt 1 ] || [ "$#" -gt 2 ] || [ ! -f "scripts/smoke/$1.py" ] || { [ "$#" -eq 2 ] && [ "$2" != --lid ] && [ "$2" != main ] && [ "$2" != other ]; }; then
    sed -n '6,18p' "$0" >&2
    exit 64
fi

bin=.build/smoke
mkdir -p "$bin"
for tool in probe ax drag pointer; do
    if [ ! -x "$bin/$tool" ] || [ "scripts/smoke/$tool.swift" -nt "$bin/$tool" ]; then
        swiftc -O -o "$bin/$tool" "scripts/smoke/$tool.swift"
    fi
done

check=$1
shift
KOKO_SMOKE_BIN="$PWD/$bin" exec python3 -I "scripts/smoke/$check.py" "$@"

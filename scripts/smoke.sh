#!/bin/sh
# Runs one smoke check against the installed koko.spaces on the real desk.
# These replace most of a release gate's hand checks; the physical ones
# (plugging a display, closing the lid) still need a person, and desk_check
# reports what they left behind.
#
# Usage: scripts/smoke.sh <check>
#   setup        open TextEdit and Calculator in workspace 1 and a Finder window in workspace 2
#   desk_check   displays, workspaces, and whether any parked window shows
#   parking      parked windows across six arrangements of a second display (needs displayplacer)
#   race         an app activation followed at once by a switch: does the desk snap back?
#   prompts      relaunch koko, then name prompt, Rename… and Esc, the keyboard after the last send and after a switch to an empty workspace, show all with a minimized window
#   zones        drag snapping into both halves and the focus border (needs a two-zone layout such as Halves)
#   teardown     close the windows setup opened
#
# Needs: koko running and trusted, workspaces 1 to 3, and the Accessibility
# permission for the terminal that runs this (keys, clicks and drags are
# synthesized). The checks switch workspaces, move the pointer and press keys:
# run them when the Mac is not in use.
set -eu

cd "$(dirname "$0")/.."

if [ "$#" -ne 1 ] || [ ! -f "scripts/smoke/$1.py" ]; then
    sed -n '6,14p' "$0" >&2
    exit 64
fi

bin=.build/smoke
mkdir -p "$bin"
for tool in probe ax drag; do
    if [ ! -x "$bin/$tool" ] || [ "scripts/smoke/$tool.swift" -nt "$bin/$tool" ]; then
        swiftc -O -o "$bin/$tool" "scripts/smoke/$tool.swift"
    fi
done

KOKO_SMOKE_BIN="$PWD/$bin" exec python3 -I "scripts/smoke/$1.py"

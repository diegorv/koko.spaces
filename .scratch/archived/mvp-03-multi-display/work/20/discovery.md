# Issue 20 discovery: the smoke checks use the owner's real apps

Base: main at c8e4232. Scripts only; no koko code changes.

## Files that change

- `scripts/smoke/ax.swift:5-22`: a `window <id> move|close|focus|minimize|unminimize|minimized` mode that finds the window by CoreGraphics id (`_AXUIElementGetWindow`) in its owner's AX windows. The owner runs Chrome, VS Code and terminals too, so `window 1` of an app (today's `move_window`, the TextEdit AppleScript) can be theirs.
- `scripts/smoke/kk.py`: `APPS` (bundle id, path, how to open one more window; the one comment naming Calculator and TextEdit), `open_window` (records `{app, id, role, launched}` in `.build/smoke/owned.json`), `role`, `release`, `focus`, `move_onto`, `window`, `frame`, `focused`; `snap_into` takes a window id; `click_bare_desktop` and a new `aside_bare_point` move owner windows aside when no point is bare. `app_windows`, `shown_frame`, `activate`, `move_window`, `front` go (no caller left).
- `scripts/smoke/setup.py`, `teardown.py`, `zones.py:1-41`, `inset.py:1-33`, `prompts.py:1-131`, `race.py:1-54`, `displays.py:1-239`, `parking.py:70-88` (labels name the windows' apps), `unplug.py:16,24,113-116` (the known Calculator log line goes), `scripts/smoke.sh:8,17` (usage), `docs/spec/zones-drag-and-snap.md:200` (the one line describing what `zones` drives now).

## Plan (roles)

- doc (dragged, snapped, sent, minimized): a Terminal window in HOME. free (no border, sent along, show all): a Chrome window (`open -na "Google Chrome" --args --new-window about:blank`) in HOME. other: Finder in OTHER (stays). second: Finder on the second display (stays). solo: the first of Spotify, WhatsApp, KokoBrain, Claude, GitHub Desktop that is installed and not running, launched in OTHER; `race` activates it too (a parked window of a hidden workspace, so activation then switch).
- `displays` opens its own windows, rotating: A moved VS Code (`code -n`), dragged iTerm, sent Chrome; B dragged Chrome, moved iTerm, sent VS Code. It releases them in its `finally`.
- Every action on a role window goes by id: `focus` (AX raise + main + app frontmost) replaces `activate(app)`, so the keyboard lands on the smoke's window and not the owner's.
- `teardown` = `release(every recorded id)`: closes those windows by their close button, quits only apps recorded as launched by the smoke, drops them from the record. Nothing unrecorded is closed or quit, so Herdr, T3 Code and an already-open Chrome keep running with their windows.
- No point bare: the windows over a point 24 pt inside the visible frame's bottom-right corner move left by Accessibility until it is bare (same display, so membership stays), and move back after the step; the label says which were moved.

## Prior art

`53ae9f8` (displays closes the windows it opened), `kk.free_roles` (an undo closure), `ax focused`.

## Defaults taken

- kitty is not driven: it has no scripting to open a window in a running instance, and `open -na kitty` starts a second process that only a pid-based quit could undo. Terminal and iTerm cover the terminal role.
- Not installed: `open_window` fails a check naming the app and path. solo with every candidate already running: setup says so and launches none; `race` then activates one of the owner's single-window windows parked in a workspace no display shows, left where it is, or drives two apps when there is none (installed but busy is not a failure).
- `prompts`' "front app is not a parked one" becomes "the keyboard is with neither sent window": with the owner's Chrome shown elsewhere, Chrome in front is legitimate; `check_keyboard_not_parked` still follows.
- docs/spec: the dated hand-check records that name TextEdit/Calculator stay (they record what was run then); only zones-drag-and-snap.md:200 describes the check as it is now.
- The manual check (arrangement A, the full run on the owner's Mac) moves windows, presses keys and changes the display arrangement: not run in this unattended build; left open for an agent run when the Mac is free.

## Risks

- Terminal and iTerm may round a window's size to the character grid, which `zones`' ±2 pt width check would catch (labels name the app). Tolerances kept.
- An app launched by the smoke that restores its last session (Chrome, VS Code) opens extra windows; the front new one is the smoke's, the rest go when teardown quits the app.
- koko may re-fit a zoned owner window moved aside; then no point is bare and the step fails with that label.
- Multiple displays: no koko behaviour changes; the checks run on both displays as before.

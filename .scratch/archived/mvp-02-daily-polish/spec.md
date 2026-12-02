# MVP 02: daily polish

The owner's decisions and the checks behind them are in [`docs/decisions/mvp-02-scope.md`](../../../docs/decisions/mvp-02-scope.md). That file is the spec: what comes in, what stays out, and why. This folder holds the Issues that build it.

## What MVP 02 delivers

- Parked windows stay out of sight whatever the display arrangement.
- Sending the last shown window away leaves no invisible window with the keyboard.
- A window that appears off-screen while koko runs is rescued at once.
- Any workspace can be deleted, not only the active one.
- ⌃⌥⌘B toggles with the previous workspace; ⌃⌥⌘C cycles the windows stacked in a zone.
- Your own zone templates: save, rename, overwrite.
- A `settings.json` and a Settings window: hotkeys with a key recorder, focus border, bar inset, launch at login, restore defaults, version.
- `koko state`: a read-only, versioned view of the desk for agents and scripts.
- A diagnosis of the move that fails on every display change.

## Out of scope

Everything the scope file lists under "Out of MVP 02": missing-app members and all that hangs on them, reboot re-match, more than the main display, an ignore list, send and follow, a workspace-name HUD, swapping numbers, new built-in shapes, drag polish, a CLI that changes anything.

## Checking on the real Mac

`scripts/smoke.sh` drives the installed app. An Issue whose behaviour it covers names the check to run after install; the owner runs it, or an agent does when asked.

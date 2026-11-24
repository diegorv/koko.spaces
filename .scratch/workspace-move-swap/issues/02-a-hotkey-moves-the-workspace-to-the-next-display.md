# 02: ⌃⌥⌘⇧→ and ⌃⌥⌘⇧← move the focused workspace to the next/previous display

**Status:** needs-info

**Blocked by:** 01

**What to build:** See `../spec.md`. The display hotkeys become an explicit move (Issue 01's rule), and ⌃⌥⌘→/⌃⌥⌘← are freed for Issue 03.

Proposal (to confirm with the owner):
- ⌃⌥⌘⇧→ and ⌃⌥⌘⇧← (free today: `sendModifiers` is ⌃⌥⌘⇧ with digits only) run `moveWorkspace(from: targetDisplay, to: <next/previous in displaysInReadingOrder>)`, wrapping, "No other display" with one display, as `moveShownWorkspace` does today.
- `HotkeySettings.moveWorkspaceToNextDisplay`/`...Previous` keep their names and get the ⇧ defaults; `HotkeyRow` titles stay "Move workspace to next/previous display".
- No default hotkey for swap; `koko swap` only. An unbound "Swap workspace with next display" row is possible if the owner wants one.

## Questions for the owner

1. ⌃⌥⌘⇧→/⌃⌥⌘⇧← for move, OK?
2. A swap hotkey: none, or one (which keys)?

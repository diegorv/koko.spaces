# Move and swap are two commands

On 2026-11-24 the owner asked for workspace 3 (T3 Code, on the MacBook) to go to the AW2724HF. `koko move-workspace 3 --display <AW>` swapped the two displays, so workspace 1 (GitHub Desktop, Herdr, VS Code), which the AW showed, landed on the MacBook. The owner: a swap must be an explicit command, never the side effect of moving a workspace between displays.

Today one body, `swapShownWorkspaces(from:to:)` (`Sources/KokoCore/Workspace/WorkspaceState+MoveWorkspace.swift`), serves `koko move-workspace` and ⌃⌥⌘→/⌃⌥⌘←. The CLI swap was decided in cli-evolution Issue 15 (case 3, owner answer 8, 2026-11-23); the hotkey swap in daily-workflow-gaps Issue 02 (owner answers 2026-11-22). This feature replaces both decisions. The `koko swap` here exchanges two displays' workspaces; the "swap placements" command cli-evolution rejected (R6) is a different thing and stays out of scope.

## Owner decisions, 2026-11-24

- **Move** and **swap** are different operations and are declared differently, on the CLI and on hotkeys.
- **Move** (`koko move-workspace <workspace> --display <display>`, ⌃⌥⌘⇧→/⌃⌥⌘⇧←): the workspace goes to the display; the workspace that display showed is hidden, always (it is never what fills the display left, so a move never ends as a swap). The display the workspace left shows the lowest-numbered hidden workspace whose preferred display (`koko prefer`) is that display; with none, a hidden empty workspace that prefers no other display; with none, a new workspace, as ⌃⌥⌘N mints it (no name prompt, no build mode).
- After a move, ⌃⌥⌘B on the destination display brings back the workspace the move hid. The other display's `previous` is left as it was.
- A move says what it did: its reply (dry run included) and its HUD name the workspace the display it left now shows, and say when it was created.
- A move there and back is no longer an undo: the first move's hidden workspace stays hidden. ⌃⌥⌘B on the destination, ⌃⌥⌘<n> or `koko switch` brings it back.
- **Swap** (`koko swap <workspace> --display <display>`): the workspace and the display are both named, because there may be more than two displays. The workspace goes to the display, and the workspace that display showed goes to the display the first one left. A hidden workspace is refused (use `move-workspace`). No hotkey.
- ⌃⌥⌘⇧→/⌃⌥⌘⇧← move the focused display's workspace to the next/previous display in reading order (main first, then by x, then y), wrapping, as today's ⌃⌥⌘→ does.
- ⌃⌥⌘→/⌃⌥⌘← are free once this lands, until Issue 03 makes them reorder workspaces.
- No migration: on install the owner runs Restore defaults in Settings (or deletes `hotkeys` from `settings.json`), because `settings.json` stores every hotkey and keeps today's ⌃⌥⌘→.

## Terms

- **Workspace move** (GLOSSARY): the move above, never a swap; `koko move-workspace` and ⌃⌥⌘⇧→/⌃⌥⌘⇧←.
- **Workspace swap** (new GLOSSARY entry): the explicit exchange of two displays' workspaces; `koko swap`.
- **Preferred display** (GLOSSARY): gains a second reader, the move.

## Issues

| # | Issue | Status |
|---|---|---|
| 01 | Move hides instead of swapping, `koko swap` is the explicit swap, ⌃⌥⌘⇧→/⌃⌥⌘⇧← move | ready-for-agent |
| 02 | (merged into 01 by the owner, 2026-11-24) | resolved |
| 03 | ⌃⌥⌘→/⌃⌥⌘← reorder workspaces | ready-for-agent |
| 04 | `koko renumber <workspace> <n>` | ready-for-agent |

Reviews before implementation: `work/spec-review.txt` (five reviewers, 2026-11-24) and `work/audit-implicit-effects.txt` (CLI and hotkey audit; its other themes become their own features).

No compatibility (owner, 2026-11-22; memory "koko files reset freely"): `state.json` and `settings.json` may be rebuilt; no migration.

Multi-display status: every behavior here is multi-display. Core and Engine tests on fixture A (MacBook + AW) and a three-display fixture; hand checks on the owner's Mac are listed in Issue 01 and not done yet.

## Known limits, accepted

- A hidden workspace can come back by itself as before: a comeback of one of its left-alone windows, or a ruled app's new window, shows it on the focused display (its preferred display for a rule), which can hide the moved workspace again. The rules for that are in the audit's "crossings and rules" theme, not here.
- What a move puts on the display it left depends on the preferred displays, which `--if-rev` does not guard (they are in `koko rules`, not in the revision). The reply's message says what happened.

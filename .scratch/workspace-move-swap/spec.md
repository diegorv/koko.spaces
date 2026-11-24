# Move and swap are two commands

On 2026-11-24 the owner asked for workspace 3 (T3 Code, on the MacBook) to go to the AW2724HF. `koko move-workspace 3 --display <AW>` swapped the two displays, so workspace 1 (GitHub Desktop, Herdr, VS Code), which the AW showed, landed on the MacBook. The owner: a swap must be an explicit command, never the side effect of moving a workspace between displays.

Today one body, `swapShownWorkspaces(from:to:)` (`Sources/KokoCore/Workspace/WorkspaceState+MoveWorkspace.swift`), serves `koko move-workspace` and ⌃⌥⌘→/⌃⌥⌘← (daily-workflow-gaps Issue 02, owner answers 2026-11-22). This feature replaces that decision.

## Owner decisions, 2026-11-24

- **Move** and **swap** are different operations and are declared differently, on the CLI and on hotkeys.
- **Move** (`koko move-workspace <workspace> --display <display>`): the workspace goes to the display; the workspace that display showed is hidden. The display the workspace left shows the lowest-numbered hidden workspace whose preferred display (`koko prefer`) is that display; with none, an empty workspace, as if made by "new workspace".
- **Swap** (`koko swap <workspace> --display <display>`): the workspace and the display are both named, because there may be more than two displays. The workspace goes to the display, and the workspace that display showed goes to the display the first one left.
- ⌃⌥⌘→/⌃⌥⌘← stop moving workspaces between displays. Owner's idea: they reorder workspaces instead (on workspace 2, ⌃⌥⌘→ makes it 3 and the old 3 becomes 2). Open points in Issue 03.
- Hotkeys for move or swap are fine, if they are explicit. Proposal in Issue 02.

## Terms

- **Workspace move** (GLOSSARY): from now on the move above, never a swap.
- **Workspace swap** (new GLOSSARY entry): the explicit exchange of two displays' workspaces.

## Issues

| # | Issue | Status |
|---|---|---|
| 01 | `move-workspace` hides instead of swapping; `koko swap` is the explicit swap | ready-for-agent |
| 02 | ⌃⌥⌘⇧→/⌃⌥⌘⇧← move the focused workspace to the next/previous display | needs-info |
| 03 | ⌃⌥⌘→/⌃⌥⌘← reorder workspaces | needs-info |

Order: 01, then 02 (it frees ⌃⌥⌘→/⌃⌥⌘←), then 03. Until 02 lands, ⌃⌥⌘→/⌃⌥⌘← keep today's swap.

No compatibility (owner, 2026-11-22; memory "koko files reset freely"): `state.json` and `settings.json` may be rebuilt; no migration.

Multi-display status: every behavior here is multi-display. Core and Engine tests on fixture A (MacBook + AW) and a three-display fixture; hand checks on the owner's Mac are listed per Issue and not done yet.

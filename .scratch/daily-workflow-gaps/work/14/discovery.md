# Issue 14 discovery

## Today

`refresh` (`Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:437-441`) takes the observed frame of a shown window centred on its own display as its shown frame only; no placement changes. Only a drop (`Drag/WorkspaceState+Pointer.swift:108-113`) and `keepBelowBar` (`WorkspaceState+Observed.swift:330-336`) write a free placement. koko tells its own moves apart today by `Observation.windowsBeingMoved` (restore or park pending, under way, or landed at or after the observation: `refresh` returns before adopting anything, `:436`), `drag.grab` (the drop decides) and `barMovedFrom` (set by `keepBelowBar`, cleared in `handle` on any other restore, `WorkspaceState+Handle.swift:21-26`).

Neither is enough alone: once koko's restore has landed, the first observation sees macOS's answer to it, which can differ from the frame asked for (clamped on a smaller display, a free frame mapped from another display: Issue 13). Taking that answer would undo Issue 13.

## Plan

1. `TrackedWindow.unansweredRestore: Frame?` (optional, so a saved state without it loads as nil, no schema bump): the frame of koko's last restore of the window that no observation has answered yet. `handle` sets it for every `.restore` effect it returns (next to the `barMovedFrom` loop), so every koko restore counts: switch, re-assert, variant, ⌃⌥⌘→/←, gather (seat), accordion, show all, send, drop's below-bar fix, `keepBelowBar`.
2. In `refresh`, once the window is shown and not in `windowsBeingMoved`: the answer clears `unansweredRestore`. In the own-display branch, the free placement takes `candidate.frame` (display = the window's own, in the active variant and current configuration) when all hold: no unanswered restore was cleared by this observation, the frame differs from the previous shown frame, the window is not left alone, the button is up, the displays are settled, crossings are allowed (not a relaunch), koko's drag does not hold it, the view is not show all, its workspace is not hidden, and its placement is `.free`. Zoned windows keep their zone.
3. Comparing with the previous shown frame (not the placement) keeps a mapped or clamped answer from being taken by a later scan of the same frame.
4. Tests (new `Tests/KokoCoreTests/OtherAppMovesTests.swift`): (a) test first, free window observed at a new frame, switch away and back restores it there; (b) koko's own frames (a switch's restore answered clamped, parking, below the bar, ⌃⌥⌘→ answered clamped) never become the placement, nor a frame seen while the restore is pending; (c) a zoned window moved by another app comes back to its zone.
5. Specs: `docs/spec/zones-drag-and-snap.md` ("A drop changes the placement"), `docs/spec/switching-and-show-all.md` (line 15), `docs/spec/displays.md` (move the shown workspace, round trips): a free window's placement follows any app's move or resize; zoned windows do not.

## Prior-art tests

`SwitchTests.twoWorkspaces` (two workspaces, a zoned and a free member), `MoveWorkspaceTests` (`barredB`, the clamped answer, `observed(_:)`), `BelowTheBarTests` (inset fixture).

## Risks

- An app that applies koko's restore late (the first observation after the landing sees an older frame, the next the final one) would have that final frame taken as another app's move when it differs from the placement. Not handled: rare and visible; the next drop or move fixes it.
- Another app moving a window after koko's restore landed but before any observation saw it: that move counts as koko's answer and is not kept. Rare; recoverable by moving again.
- Existing tests that compare whole states or windows after a restore see the new field.
- Manual check on the owner's Mac and `scripts/smoke.sh displays` three runs: left to after install.

## Defaults taken

- A move during show all, or at a relaunch, changes no placement (same as a drop in show all; a relaunch puts windows back).
- No reseat: the placement stays free, so the seats do not change.

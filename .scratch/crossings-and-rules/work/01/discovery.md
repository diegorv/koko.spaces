# Issue 01 discovery: an outside move across displays is put back

## Files that change

- `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift`: `apply` (:271-274, the `cross` loop) splits crossings into kept-rule crossings and put-backs; `observe` (:35-47) merges the put-back HUD lines with the size-report lines into one `.announce`; doc comments of `observe`, `apply`, `Refresh.crosses`, `refresh` (:459-462).
- `Sources/KokoCore/Workspace/WorkspaceState+Membership.swift:56-67`: `cross` doc (now drops and the kept cases only); no code change.
- Tests: `Tests/KokoCoreTests/CrossingDisplaysTests.swift` (observation tests :131-317, :661-726, :892-920 change to put-backs; new put-back, loop and display-change tests), `RandomSequenceTests.swift` (`crossingsByObservation` becomes put-backs counted from the HUD line; `zoneSizeReports` counts only "doesn't fit" lines), plus whichever of `ObservedTests`, `DropTests`, `MembersOnEveryDisplayTests`, `SeatsTests`, `EngineEveryDisplayTests` pin an observed join.
- Docs: `docs/spec/displays.md` (:79-81, :283-284, :322), `docs/spec/windows-come-and-go.md` (:50, :138-140, :168), ADR-0010 (the "Moving a window to another display" line, amended), GLOSSARY (new "Crossing" entry under Displays and the desk).

## Plan

1. In `apply`, after the left-button guard (story 55: nothing is pulled from the user's hand; the crossing is seen again on the next scan), each observed crossing of a window that is not left alone, whose own workspace is not the one the destination shows, and that is not a hidden workspace's member during show all, is put back: visibility becomes the frame of its placement in the current configuration on its own display (`frame(of:window:in:on:)`: the zone's `zoneFrame`, or the free frame mapped onto it), falling back to its last shown frame mapped there; effect `.restore` plus the line "<app> moved back to <display name>" (app: the observed app's name, else bundle id; display: `name ?? id.key`, as in `WorkspaceState+Send.swift:161`). Member, workspace and placements are untouched.
2. Kept as today (`cross` before the button guard): during show all a hidden workspace's member; a member whose workspace the destination already shows (target == source, `CrossingDisplaysTests` :272); a left-alone window (koko never moves one); a window whose own display is not connected.
3. Restores ordered with `keepBelowBar`'s, ahead of the comeback's.
4. Loop guard: the existing `windowsBeingMoved` check in `refresh` (:484) returns `.stays` while the put-back restore is in flight, so a second observation in a row gives no restore.

## Prior-art tests to copy

`CrossingDisplaysTests` fixtures (`desk`, `terminal`, `notes`, `zone(_:on:at:)`, gates test :197 for `windowsBeingMoved`), `OtherAppMovesTests` for restore answers.

## Risks

- A free drop (or resize) with the cursor on its own display and its centre on the other (`drop`, :112) was left to the next observation, which would now put it back; `DropTests` pinned it as a drag joining. Resolved in build: `drop` crosses it to the display holding its centre at the drop (`Sources/KokoCore/Drag/WorkspaceState+Pointer.swift`).
- During show all a drag has no koko grab (`grab` returns nil), so dragging a shown workspace's window across displays is put back once the button is up.
- A native-tab swap seen on the other display is an observed crossing too: put back.

## Defaults taken

- The kept cases in Plan 2 are not named by the Issue; each keeps an existing pinned behaviour or avoids moving a window koko never moves.

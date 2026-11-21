# 22: A dragged window stays while the button is down

**What to build:** With a second display below the main one, dragging a tall window by its title toward the main display's lower half moves its centre onto the other display while the cursor is still on the main display. The next observation then takes the window out of every workspace, because `refresh` (`Sources/KokoCore/Workspace/WorkspaceState+Observed.swift`, the last lines: a shown window centred on another display `.leaves`) does not look at the drag in progress, so the drop finds no tracked window and nothing snaps; the window stays where it was dropped, out of every workspace. Seen on the real Mac 2026-11-21 with the AW2724HF main and the MacBook below it: TextEdit (996 pt tall) dropped with the cursor at y=594 in either half stayed at y=582 with no zone and no focus border, three times out of three with `scripts/smoke/drag.swift`; a slower drag, where the window lagged behind the cursor and its centre stayed on the main display, snapped every time. While koko's drag of a window is in progress (`WorkspaceState.drag`), its centre on another display must not make it leave; the drop decides, by the cursor, as the spec says ("Drop with the cursor on another display removes the window from every workspace").

**Files:** Sources/KokoCore/, Tests/KokoCoreTests/, docs/spec/

**Blocked by:** none

**Status:** resolved

**Notes:**

- Only the shown-window branch of `refresh` changes; parked windows and the park-point rule stay as they are. A window koko does not drag (another app moving it, a drag of an untracked window) still leaves as today.
- After a drop in a zone the snap moves the window onto the main display; after a free drop whose centre lands on another display the existing rule applies (`DropTests.a free drop …`, `WorkspaceState+Observed.swift:313-314`), so nothing has to change there. Check that a drop with the cursor on the other display still removes the window.
- The same can happen with any neighbour (above, to a side) and a window large enough that its centre crosses before the cursor does; the test can use the side display fixture.
- Update the spec lines that describe leaving by moving to another display (`zones-drag-and-snap.md`, `windows-come-and-go.md`, `displays.md`) with the new rule and its evidence.
- Multiple displays: this is a multi-display behavior; the hand check below is on two displays.

- [x] Test first (SW-20): during koko's drag of a tracked window, an observation that sees its centre on another display keeps it in its workspace; the drop in a zone with the cursor on the main display snaps it there.
- [x] Test first: without a drag in progress the window still leaves, and a drop with the cursor on another display still removes it.
- [x] Manual check after install, with a display below the main one: `scripts/smoke.sh zones` passes and the snapped frames start at the top of the main display's visible frame.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-21, branch `issue/22-a-dragged-window-stays-while-the-button-is-down`: during koko's drag of a tracked window, an observation that sees its centre on another display keeps it in its workspace until mouse-up; the zone drop snaps it onto the main display. Spec lines in zones-drag-and-snap.md, windows-come-and-go.md and displays.md updated. Full suite passed at dc748bb (225 tests in 35 suites and 454 tests in 54 suites, exit=0); typecheck and lint pass. Reviews: round 1 APPROVED, round 2 APPROVED after a fix round (spec line on when the drag state resets). The manual `scripts/smoke.sh zones` check with a display below the main one is still open for the owner.
- 2026-11-21, smoke on the real Mac with this branch installed (6d4da7b): AW2724HF main with the MacBook below at (242,1080), `scripts/smoke.sh zones` passed three runs out of three, TextEdit snapped to (960,84,960,996) and (0,84,960,996) with the focus border around it; back to the MacBook main with the AW2724HF above, `zones` and `desk_check` passed.

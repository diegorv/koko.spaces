# Issue 22 discovery

## Files that change

- `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:304-314` (`refresh`, shown-window branch): after the main-display and park-point checks, a window that `drag.grab` holds (armed, moving or resizing) returns `.stays`, frame not adopted. Doc comments of `refresh` (`:258-273`), `Refresh.leaves` (`:245-247`) and `observe` (`:4-8`) name the new exception.
- `Tests/KokoCoreTests/DropTests.swift`: new tests (below).
- `docs/spec/windows-come-and-go.md:95-101,131`, `docs/spec/zones-drag-and-snap.md:103-109,199-201`, `docs/spec/displays.md:55-61,224`: the exception, its evidence, and the Issue 22 hand-check note (multi-display).

## Plan

1. Test first in `DropTests` with `Fixtures.sideDisplay` (to the right of the main display): grab window 11 near its left edge, drag so the cursor sits in the right-half zone at (1_450, 300) while the frame's centre (x 1_830) is on the side display; an observation of that frame keeps window 11 tracked and a member; the mouse-up snaps it (restore to `rightHalf`, zone placement). → verify: fails before the change (window gone, no effect).
2. Guard tests: (a) during a drag of window 12, window 11 seen centred on the side display still leaves (the grab is per window, not "any drag"); (b) after the observation kept the dragged window, a drop with the cursor on the side display still removes it. Already covered: `ObservedTests.a window now centred on another display…` (no drag), `DropTests.a drop with the cursor on another display…`.
3. Change `refresh` → verify: `scripts/test-file.sh Tests/KokoCoreTests/DropTests.swift`, `ObservedTests.swift`.
4. Spec docs → verify: grep line refs against the edited code.
5. Targeted checks: typecheck + lint, DropTests, ObservedTests, DragTrackerTests, RandomSequenceTests (runs random drags across displays and observations).

## Prior art

- `DropTests.dragAndDrop` helper and `a drop with the cursor on another display…` (two displays); split into down/dragged/observed/up steps by hand, as `a drop after a switch parked the grabbed window changes nothing` does.

## Defaults taken

- "Drag in progress" = `drag.grab?.window == key` for any non-idle drag state, including `.armed` (button down, not yet moved), matching the Issue title.
- The exception sits after the park-point check, so ordering of the two existing exceptions is unchanged; parked windows are untouched.
- Not adopting the off-main frame during the drag (the recorded frame stays the last on-main one), as for the other `.stays` exceptions; the drop decides the frame.

## Risks

- If an observation arrives after the mouse-up but before the drop is handled, nothing changes (events are handled in order; the drop resets `drag` to `.idle`).
- A free drop (⇧ or no zone) with the cursor on main and the centre on the other display records nothing, then the next observation (drag idle) removes it: unchanged, per the Issue Notes.
- Multiple displays: unit tests use the side display fixture; the hand check with a display below (`scripts/smoke.sh zones`) is left to the owner after install.

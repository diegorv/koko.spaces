# 16: Moving a zone divider works on any display

**What to build:** Resizing a window in a zone by an edge inside the layout moves that edge's divider, but only on the main display: `moveDividers` (`Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:94-144`) is called with `main` (`:72-76`), reads the main display's layout and measures the dropped frame as a fraction of the main display's visibleFrame (`:98-102`), writes the main display's layout (`:125`) and restores windows placed on `main.id` in the main visibleFrame (`:128-134`).

Make it work on the grabbed window's display:
- `drop()` passes `moveDividers` the grabbed window's display, `windows[grab.window].display`. That display cannot change while the button is down, because the drag hold (`WorkspaceState+Observed.swift:316`) keeps the window, so `Grab` needs no new field. The grab switch (`Sources/KokoPlatform/Pointer/PointerService.swift:212-224`) re-sends `.down` for another window, so a display stored at mouse-down could go stale.
- `moveDividers` uses that display's visibleFrame and the zone layout of the workspace shown there (one layout per arrangement since Issue 12), and restores only the shown, not left-alone members of that workspace in changed zones, in that visibleFrame.
- A resize whose cursor ends on the other display moves no membership and changes no layout of the other display. This relies on Issue 04 (`drop()` finds the workspace that owns `grab.window`, not the main display's, `WorkspaceState+Pointer.swift:55`) and Issue 06 (the cross-display branch, `:59-62`, applies to a move only, so a resize reaches `moveDividers`).
- Remove Issue 09's guard that keeps `moveDividers` to windows on the main display. Issue 09's test "a resize by an edge of a zoned window shown on the AW changes no zone rect and records a free placement…" then fails: find it by that name and replace its AW half with the new expectation, without deleting it. The Comments record that owner decision 2 approves the change.

`ZoneGeometry+Divider` (`Sources/KokoCore/Zones/ZoneGeometry+Divider.swift`) is unchanged.

**Files:** Sources/KokoCore/Drag/WorkspaceState+Pointer.swift, Tests/KokoCoreTests/, Tests/KokoPlatformTests/EnginePointerTests.swift, docs/spec/zone-resize.md

**Blocked by:** 13

**Status:** resolved

**Notes:**

- Line numbers are from main before Issue 02. Issues 02-15 move them; find the code by the names given.
- ZoneResizeTests builds its state on `Fixtures.mainDisplay` (`Tests/KokoCoreTests/ZoneResizeTests.swift:5-7`). Parameterise the existing cases by display so the same cases run on the main fixture and on the AW2724HF of the owner-geometry fixture A (Issue 02). The hard-coded dropped frames (1512×949 today) become fractions of that display's visibleFrame.
- The 0.1 minimum zone and the divider magnet are fractions, so they come out a little larger in points on the 1920-wide AW2724HF. This is accepted.
- The display comes from the grabbed window, not from the cursor, because the cursor can cross the y=0 seam between the AW2724HF and the MacBook while an edge is dragged.
- In Quarters the middle line is two dividers: the top-left and top-right zones' bottom edges only touch at a corner, so dragging the top-left zone's bottom edge moves only the left column (`ZoneResizeTests.swift:223-224`).
- Multiple displays: this Issue brings divider resize to every display. Status to record in the spec: core- and Engine-tested on fixture A; hand-checked on the AW2724HF; the seam case core-tested only; three displays not checked.

- [x] Test first (SW-20): ZoneResizeTests parameterised by display run the Halves, Quarters, Priority, outer-edge, shift, left-alone, corner and 49% magnet cases on the AW2724HF of fixture A, with the same results as on the main display, each dropped frame written as a fraction of that display's visibleFrame.
- [x] Test first: a resize of the top-left zone of Quarters on the AW, whose bottom edge is dragged past y=0 so the cursor ends on the MacBook, keeps the window a member of the AW's workspace. The AW workspace's layout becomes (0,0,0.5,0.9), (0.5,0,0.5,0.5), (0,0.9,0.5,0.1) and (0.5,0.5,0.5,0.5) (`minimumZoneFraction` 0.1). The top-left and bottom-left windows are restored inside the AW's visibleFrame, and the MacBook workspace's layout and windows are unchanged.
- [x] Test first: a workspace snapped on the MacBook, switched onto the AW and resized there by an inner edge moves its divider and restores its neighbours inside the AW's visibleFrame.
- [x] Issue 09's test "a resize by an edge of a zoned window shown on the AW changes no zone rect and records a free placement…" is kept, with its AW half replaced by the new expectation, and the Comments record why.
- [x] Test first: a divider moved on the AW in arrangement A is still moved in the seeded AW-alone layout after a lid close, and in configuration A's layout after the lid open (DisplayChangeTests).
- [x] Test first: EnginePointerTests, two-display resize: the divider move on the AW emits restores at frames inside the AW's visibleFrame only.
- [x] Manual check after install (owner; recorded in Comments): in arrangement A, moving the divider between two snapped windows on the AW2724HF resizes both, and the MacBook's windows do not move.
- [x] docs/spec/zone-resize.md describes divider resize on any display, with its multi-display status. None of `:3`, `:88`, `:128`, `:155`, `:159-163` and `:186` still says that only the main display's layout changes, that a cross-display resize removes the window, or that other displays are untracked.
- [x] The typecheck check and the full suite pass.

## Comments

### 2026-11-22, branch issue/16-divider-resize-on-any-display (build)

Red first: `ZoneResizeTests` parameterised by desk (main fixture, AW2724HF of arrangement A) for the Halves 62 %, 49 % magnet, Quarters top row, Priority, stacked top edge, left-alone, both corner, outer-edge and ⇧ cases, plus the new "a bottom edge of the AW2724HF's top-left quarter dragged past the seam onto the MacBook moves the AW2724HF's divider only" and "a workspace snapped on the MacBook, switched onto the AW2724HF and resized there by an inner edge moves its divider there" (committed failing in bc42972). `DisplayChangeTests` "a divider moved on the AW2724HF in arrangement A is kept in the lid-closed layout seeded from it and in arrangement A's after the lid opens" and `EnginePointerTests` "on arrangement A a divider moved on the AW2724HF emits restores inside its visible frame only" were checked red against the code without the fix before committing.

Replaced under owner decision 2 (zones on the external display too), old name → new name:
- Issue 09's `MainDisplayReadsTests` "a resize by an edge of a zoned window on the AW2724HF records a free placement, and on the MacBook moves the divider" → "a resize by an edge of a zoned window moves the divider on the AW2724HF and on the MacBook". Its AW half now expects the divider at 1100/1920, Notes' placement unchanged and one restore inside the AW2724HF's visible frame; the MacBook half is unchanged. (The Issue text names this test "a resize by an edge of a zoned window shown on the AW changes no zone rect and records a free placement…"; the name in the tree was the one above.)

Manual check (owner, after install): not run yet.

### 2026-11-22, branch issue/16-divider-resize-on-any-display (deliver)

Divider resize now works on any display: a resize by an inner edge of a zoned window moves the divider of the workspace shown on that window's display, and restores its neighbours inside that display's visibleFrame. Fix round after review 1: removed the stale Not-covered bullet in `docs/spec/displays.md`, and corrected the evidence lines in `docs/spec/zone-resize.md`. Typecheck: `swift build --build-tests` exit 0, `scripts/lint.sh` exit 0. Full suite at b2b8266: `swift test` exit 0, 640 tests in 63 suites passed. Reviews: round 1 APPROVED (review.md, 1 minor, 2 nits, all fixed), round 2 APPROVED (review-2.md, 1 nit on `docs/spec/displays.md:263`, left for Issue 17's spec pass). Manual check (owner, after install): not run yet.

- Hand check, 2026-11-22, by the agent on the owner's Mac (arrangement A, main at da29fc9 installed, Halves on the AW2724HF's workspace 2): a Finder window snapped into the AW's left half at (-242,-996,960,996) and TextEdit into its right half at (718,-996,960,996); dragging their shared edge 200 pt to the right left Finder at (-242,-996,1160,996) and TextEdit at (918,-996,760,996), and every tracked window on the MacBook kept its frame.

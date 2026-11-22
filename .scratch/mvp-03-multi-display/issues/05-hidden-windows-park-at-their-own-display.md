# 05: Hidden windows park at their own display's corner

**What to build:** After Issue 04 windows on every display are members, but hidden windows still park at the main display's corner, and only a parked window seen on the main display counts as an escape. From this Issue a hidden window parks at the corner of its own display, `TrackedWindow.display` (the display it was last shown on), falling back to main when that display is gone (ADR-0010, amending ADR-0003). A parked window seen on any display away from its park point is an escape. Line numbers below are from main at 9320820; Issues 02-04 move them.

Parking:
- `parkPosition(of:on:)` (`WorkspaceState+Switch.swift:149-158`) is called with the window's own display, falling back to main when that display is not connected. Today it is always called with main.
- Deleting a hidden workspace (`WorkspaceState+Delete.swift:40-41`) and the ⌘Tab bring-in while building (`bringIntoActiveWorkspace`, `WorkspaceState+Activated.swift:84-102`, free placement on `main.id` at `:97`) record each window's placement on its own display, not `main.id`. The restore on the main display then maps the frame with Issue 04's helper and sets the window's `display` to main.

Escapes and park points:
- A parked window's sighting or landing is its park point (it sets `parkedTopLeft`) when its centre is on no display, or when its x is within `parkPointTolerance` of its computed park point's x. macOS refuses a park's y, not its x, so a park whose y was refused on a neighbour display is still a park point.
- An escape is a sighting of a parked window centred on a connected display outside that point. It is re-parked at its own display's corner and never re-membered. Today only a sighting on main counts (`WorkspaceState+Observed.swift:285-294`), and the re-park targets main (`:210-213`).
- `isAtParkPoint` (`WorkspaceState+Observed.swift:329-333`), `windowsLeftAtParkPoint` (`:341-359`) and `parkLanded` (`WorkspaceState+Handle.swift:30-43`) compute the park point on the window's own display and follow the rule above. Today a parked window seen off the main display records its position as its park point (`WorkspaceState+Observed.swift:290-292`), and a landing centred on main is not one (`WorkspaceState+Handle.swift:43`).
- `adoptDisplays` clears `TrackedWindow.parkedTopLeft` on every window. No display change translates it today, and from this Issue the park point decides escapes on every display. The re-assert parks the windows again, and `parkLanded` or the next sighting records the new point.

**Files:** Sources/KokoCore/Workspace/, Tests/KokoCoreTests/, Tests/KokoPlatformTests/, scripts/smoke/parking.py, docs/spec/parking-and-rescue.md, docs/spec/displays.md

**Blocked by:** 04

**Status:** resolved

**Notes:**

- The park-point rule must keep three cases: a window parked at the AW2724HF's bottom-right corner (y clamped to -32 in arrangement A) stays parked; a parked window dragged by hand onto the AW is re-parked; and the `stays: true` rows of `ObservedTests."a shown window centred on another display stays in its workspace only while at its own park point..."` (line 296: `besideBothSides`, `parkedAtY` or `landedAtY` 941) pass unchanged. Reading "centred on any display" as an escape without the x rule would turn a refused-y park on a neighbour display into an escape and re-park it in a loop up to the cap.
- In arrangements A and B every park point's centre is off every display, so a window there is never an escape whatever `parkedTopLeft` holds. The `parkedTopLeft` cases use `besideBothSides` to see the clearing.
- The test that pinned the main-only rule is replaced, not weakened. Owner decisions 1-2 of 2026-11-21 approve this, and the Comments record it: `ObservedTests."a parked window observed at the park point, or showing on another display, is left where it is"` (line 972); its "showing on another display" case is now an escape.
- `parking.py` checks that the parked windows of both displays show on no display. During a run nothing parks a window at the AW's corner before Issue 09: the AW never switches before Issue 09, and the interim display change parks on main. So parking at the AW's corner is core-tested only until Issue 09, and `parking.py` here checks main-display parking in A and B. Issue 09 adds a switch on the AW.
- Random tests: seeds may draw different events once the state differs. Every guard counter stays > 0 for the three seeds; if one drops to 0, raise the run length or that event's weight and say so in the Comments, and never remove a counter or change a seed. Each new draw uses the third `SplitMix64` (Issue 03).
- Multiple displays: from this Issue hidden windows park on their own display. Status after it: core-tested on fixtures A and B; `parking` smoke-checked by the owner in A and B for main-display parking; a window parked on the AW not hand-checked across a reboot; lid closed core-tested only.

- [x] Test first (SW-20): a window of a hidden workspace last shown on the AW2724HF parks at the AW's bottom-right corner. ParkingGeometryTests gains rows with the AW as the parking display in arrangements A and B.
- [x] Test first: a parked window seen centred on the AW away from its park point is re-parked at its own display's corner and keeps its workspace. One seen at its park point on the AW's corner, with its y clamped, is left where it is. A parked window whose park was refused in y, with its x within `parkPointTolerance` of its park point's x, records that point and stays parked.
- [x] The `stays: true` rows of `ObservedTests."a shown window centred on another display stays in its workspace only while at its own park point..."` pass unchanged.
- [x] Test first: after A→B every `parkedTopLeft` is nil. With `besideBothSides`, a window parked before a frame change of a side display is not an escape at its new park point.
- [x] Test first: quit with the AW showing E and a hidden H last shown on the AW, then relaunch with the same displays. The launch effects park each H window at the AW's corner.
- [x] Test first: on fixture A, ending show all with a switch on the MacBook parks the AW's hidden windows at the AW's corner.
- [x] Test first: deleting a hidden workspace whose members were last shown on the AW, and the bring-in while building of such a window, record each placement on the window's own display. The restore on the MacBook maps the frame into the MacBook's visibleFrame and sets `display` to the MacBook, and the invariants hold.
- [x] The test listed in Notes is replaced by its per-display version, and the Comments record why.
- [x] RandomEvents and RandomEngineRun put escapes on any display. A new guard counter for "a parked window seen on a display stayed in its workspace" fails if no run ever exercises it.
- [ ] docs/spec/parking-and-rescue.md and docs/spec/displays.md state per-display parking, the escape and park-point rule, and each behaviour's multi-display status.
- [x] Manual check after install (owner, MacBook plus AW2724HF; recorded in Comments): `scripts/smoke.sh parking` passes in arrangements A and B, and `desk_check` passes.
- [x] The typecheck check and the full suite pass.

## Comments

### 2026-11-22, branch issue/05-hidden-windows-park-at-their-own-display (build)

Replaced main-only test, per owner decisions 1-2 of 2026-11-21: `ObservedTests` "a parked window observed at the park point, or showing on another display, is left where it is" becomes "a parked window seen at its park point stays, and one seen centred on any display away from it is parked again at its own display's corner". Its "showing on another display" case is now an escape (ADR-0010), and its "at the park point" frame (1511, 981) was no park point with the side display to the right (the corner is bottom-left), so the new test uses (-799, 981) and adds the escape rows. Two tests whose parked coordinates were valid only under the main-only rule keep their intent with real park points: "a parked window observed while minimized records no park point" (bottom-left points) and "a window seen shown on the main display no longer counts as at the position it was observed parked at" (`besideBothSides`). Issue 04's MembersOnEveryDisplayTests rows that pinned main-display parking (show-all end, relaunch) and main-display placements (delete, bring-in) now expect the AW2724HF's corner and placements on the AW2724HF.

Defaults taken: `isAtParkPoint` (a shown window at its park point) keeps its x-and-y check against the recorded or computed point; only the computed point moved to the window's own display. A parked window's sighting records `parkedTopLeft` only when the displays are settled, so the observation of a display change cannot re-record the old point that `adoptDisplays` just cleared. Send and the display-change re-assert also park on `parkingDisplay` (the window is on the main display there, so the effects are unchanged).

Random tests: no guard counter dropped to 0 and no run length or seed changed. `RandomEvents` draws the display an escape lands on from a third `SplitMix64` (`escapes`, seed `seed ^ 0xD1B5_4A32_D192_ED03`). New guards: `RandomSequenceTests` `parkedSeenOnAnotherDisplay` (81, 201 and 96 for seeds 1, 42 and 20 261 117) and `EngineRandomSequenceTests` `parkedSeenOnAnotherDisplay`; `RandomEngineRun`'s `moveWindow` already moved parked windows onto any display and needed no new draw.

Smoke: `parking.py` counts a parked window that shows on any display, the main one included (the 1-point sliver stays under its 2-point tolerance). Besides the listed docs, `eligibility-and-first-launch.md`, `switching-and-show-all.md`, `windows-come-and-go.md` and `workspaces.md` lost their "parks at the main display's corner" lines. The owner's manual check after install (`scripts/smoke.sh parking` in A and B, `desk_check`) is still open.

### 2026-11-22, branch issue/05-hidden-windows-park-at-their-own-display (deliver)

Delivered by merge. Fix round after review 1: a failed restore is seen at the corner of the display the window parked on (f2402e6). Full suite passed at f2402e6 (exit=0: 227 tests in 36 suites plus 513 tests in 58 suites, none failed); typecheck, lint and the targeted test files passed. Reviews: round 1 APPROVED, round 2 APPROVED (one minor docs wording note on docs/spec/parking-and-rescue.md:115 left open; that docs criterion is unticked). The owner's manual check is still open.

- Hand check, 2026-11-22, by the agent on the owner's Mac (MacBook Air M4 main, AW2724HF above at (-242,-1080), arrangement A), installed from main at f4eebd5 (Issues 01-08): `scripts/smoke.sh` setup, desk_check, parking (six arrangements, B included), zones (Halves on workspace 1), prompts, race and displays (arrangements A and B) all passed. A first `prompts` run after `displays` failed because `displays` left its TextEdit windows open (TextEdit refuses `every document whose text is`); fixed in 53ae9f8, after which displays then prompts passed. parking passed across its six arrangements (A and B included), and desk_check passed.

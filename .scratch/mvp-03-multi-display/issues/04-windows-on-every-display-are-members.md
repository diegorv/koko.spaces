# 04: Windows on every display are members with free placements

**What to build:** Owner decision 2, step 1. Every connected display already shows a workspace (Issue 03), but only the main display's windows are tracked. From this Issue a window on any display is a member of the workspace shown on that display, with a free placement there, and hidden windows park at their own display's corner (ADR-0010). Moving a window to another display still takes it out of its workspace, as in MVP 02; Issue 05 turns that into a membership move. Line numbers below are from main at 9320820; Issues 02-03 move them.

Membership on every display:
- Newcomers join the workspace shown on the display that holds their centre, with a free placement on that display. Today they join only on main: `WorkspaceState+Observed.swift:118` (the decision) and `:206-208` (the join), and `joinActiveWorkspace` sets `display: main.id` in the window and the placement (`WorkspaceState+Membership.swift:6-21`).
- First launch makes every managed window on any display a member of the workspace shown on its display (`WorkspaceState+Handle.swift:97-107` is main-only today).
- At relaunch, `takeVisibilities` (`WorkspaceState+Relaunch.swift:62-80`) keeps its physical meaning: a window centred on any connected display is shown, and its `display` becomes that display; anywhere else it is parked. The relaunch then re-asserts every connected display (below), so windows of a hidden workspace that `quit()` put back on screen (`WorkspaceState+Relaunch.swift:141-145`) are parked again. A member found on another display than the one showing its workspace is a crossing, handled as one (below).
- Rescue (`WorkspaceState+Relaunch.swift:93-123`) still centres a stray on the main display and joins it to the workspace shown there.
- A shown window's frame follows the observation on any display, not only on main (`WorkspaceState+Observed.swift:299-304`).
- A grab arms over a shown member of any shown workspace (`Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:157-167` requires the active workspace today). `drop()` looks up the workspace that owns the grabbed member, not `desk.active` (`WorkspaceState+Pointer.swift:55-56`). A free drop records `.free(grab.frame, display:)` on the grabbed window's own display when the frame's centre is on that display (`:77-79`, main only today). Snapping, the zone highlight and the overlay stay main-only until Issue 11.

Until Issue 05, crossing displays keeps the MVP 02 rule:
- "On another display" now means a display other than the window's `TrackedWindow.display`, not "not main". `Refresh.leaves` (`WorkspaceState+Observed.swift:243-250`, decided at `:317-318`) and a drop with the cursor on another display (`WorkspaceState+Pointer.swift:59-62`) still call `forgetWindow`.
- What the next scan does with such a window (a newcomer on its new display, or a re-match of the missing member) is pinned by a test and stated in the spec.

Parking and escapes:
- A hidden window parks at the corner of its own display, `TrackedWindow.display` (the display it was last shown on), falling back to main when that display is gone. Today `parkPosition(of:on:)` (`WorkspaceState+Switch.swift:149-158`) is always called with main.
- A PARKED window seen centred on any connected display, away from its park point, is an escape: it is re-parked and never re-membered. Today only a sighting on main counts (`WorkspaceState+Observed.swift:285-294`), and the re-park targets main (`:210-213`).
- `isAtParkPoint` (`WorkspaceState+Observed.swift:329-333`), `windowsLeftAtParkPoint` (`:341-359`) and `parkLanded` (`WorkspaceState+Handle.swift:30-43`) compute the park point on the window's own display, and their "centred on the main display" tests become "centred on any display".
- `adoptDisplays` clears `TrackedWindow.parkedTopLeft` on every window. No display change translates it today, and from this Issue the park point decides escapes on every display. The re-assert parks the windows again, and `parkLanded` or the next sighting records the new point.

The desk re-assert per display:
- `assertDesk(on: D)` (`WorkspaceState+Switch.swift:120-145`) restores every parked member of D's workspace, and parks every window shown on D whose workspace is shown on no display. A window on D whose workspace is shown on another display is left to that display's re-assert. A switch on the MacBook therefore gives the AW's windows no effect.
- Every restore on display D sets `TrackedWindow.display` to D.
- Every exit from show all re-asserts every connected display: a switch, `setBuildMode(true)` (`WorkspaceState+BuildMode.swift:29`) and `newWorkspace` during show all (`WorkspaceState+Switch.swift:60`). Show all (`WorkspaceState+ShowAll.swift:9-26`) restored the AW's hidden windows too, and invariant 4 breaks if only main is re-asserted.
- The relaunch ends with `rescue` and `assertDesk(on:)` for every connected display, in `displays` order (`WorkspaceState+Relaunch.swift:53` re-asserts once today).
- `followComebacks` (`WorkspaceState+Observed.swift:225-240`) treats a window as in place when it is shown and its workspace is shown on some display, or when it is parked and its workspace is hidden. It switches only for a shown member of a hidden workspace, and its fallback re-asserts the display of each comeback window, not main alone (`:239`). Without this, every Dock restore or ⌘H unhide of an AW window would switch to the AW's workspace, which Issue 03 refuses with `.activateKoko`.

Frames from another display:
- A hidden workspace can now hold free placements on the AW while the AW is still connected (the interim display-change rule below hides the AW's workspace after a resolution change). A switch on the MacBook to that workspace puts its windows inside the MacBook's visibleFrame: `frame(of:in:on:)` maps a free frame whose display is not the display passed in proportionally into that display's visibleFrame, reusing the math in `WorkspaceState+DisplayChange.swift:46-52`. Issues 07 and 08 reuse this mapping helper.
- ⌘Tab to a parked window of a hidden workspace last shown on the AW still switches the main display in this Issue (Issue 07 shows it on the AW). Its window comes back on the MacBook at a mapped frame.
- Deleting a hidden workspace (`WorkspaceState+Delete.swift:40-41`) and the ⌘Tab bring-in while building (`bringIntoActiveWorkspace`, `WorkspaceState+Activated.swift:84-102`, free placement on `main.id` at `:97`) record each window's placement on its own display, not `main.id`. The restore on the main display then maps the frame with the helper above and sets the window's `display` to main.

Invariants (`WorkspaceState+Invariants.swift`):
- Invariant 8 (`:89-92`, `windowsOnTheMainDisplay`) becomes windowsOnAConnectedDisplay.
- Invariant 4 (`:47-61`) becomes per display. A tracked, not-left-alone window is shown outside show all exactly when its workspace is shown on some display, and then its `display` is that display.
- Remove the temporary invariant from Issue 03 (no member in a workspace shown on a non-main display).

Not in this Issue:
- Hotkeys, the menu and the bar still act on the main display.
- Sending to the workspace shown on the other display is still refused, and so is deleting it (Issue 03).
- Crossing displays moves membership only from Issue 05.
- Display changes keep Issue 03's interim rule, plus one step. `adoptDisplays` (`WorkspaceState+DisplayChange.swift:20-115`) still sets every window's `display` to the new main and maps every frame onto it (`:55-61`). On any display change, including one with the AW still connected (a resolution or arrangement change), the workspace shown on a non-main display hides and its windows park on the new main, and that display, when still connected, gets a workspace by the assignment rule. Issue 06 replaces this.

**Files:** Sources/KokoCore/Workspace/, Sources/KokoCore/Drag/WorkspaceState+Pointer.swift, Tests/KokoCoreTests/, Tests/KokoPlatformTests/, scripts/smoke.sh, scripts/smoke/parking.py, scripts/smoke/setup.py, scripts/smoke/kk.py, docs/spec/windows-come-and-go.md, docs/spec/eligibility-and-first-launch.md, docs/spec/parking-and-rescue.md, docs/spec/displays.md

**Blocked by:** 03

**Status:** ready-for-agent

**Notes:**

- This Issue and Issue 05 split one risky change in two. A wrong "parked or shown" read here makes a window visible in the wrong workspace, and the owner sees it. Every new rule gets a test on fixtures A and B (from Issue 02) before the code.
- The escape rule and the park-point record can contradict each other. Today a parked window seen off the main display records its position as its park point (`WorkspaceState+Observed.swift:290-292`), and a landing centred on main is not one (`WorkspaceState+Handle.swift:43`). With "any display", decide and pin with tests which sightings and landings count as a park point. A window parked at the AW2724HF's bottom-right corner (y clamped to -32 in arrangement A) must stay parked. A parked window dragged by hand onto the AW must be re-parked.
- Interim behaviour that the spec must state: a display change (unplug, lid, a resolution or arrangement change of the external) hides the external's workspace until Issue 06. Its windows are not lost and can be shown by number on the MacBook. A window moved to another display leaves its workspace until Issue 05. ⌘Tab to a window last shown on the AW shows its workspace on the MacBook until Issue 07.
- The tests that pinned the main-only rule are replaced, not weakened. Owner decisions 1-2 of 2026-11-21 approve this, and the Comments record it: `ObservedTests."a new window on another display or an unmanaged one does not join"` (line 70), `ObservedTests."a parked window observed at the park point, or showing on another display, is left where it is"` (line 972, its "showing on another display" case is now an escape), `RescueTests."a new window centred on another display is neither rescued nor tracked"` (line 74), `FirstLaunchTests."a first launch makes exactly the managed main-display windows members of Workspace 1, moving nothing"` (line 74) and `InvariantTests."the checker reports a tracked window on another display"` (line 147). The leave and drop tests belong to Issue 05.
- `setup.py` places windows on both displays. `kk.py` gains `screen_of(window)` and `shown_on(display)`. `parking.py` checks the parked windows of both displays.
- Multiple displays: from this Issue windows on both displays are members with free placements and park on their own display. Crossing displays, zones, snap and the overlay remain as in MVP 02 or main-only. Status after it: core- and Engine-tested on fixtures A and B; `parking` smoke-checked by the owner in A and B; a tracked window parked on the AW not hand-checked across a reboot; lid closed core-tested only.

- [ ] Test first (SW-20): on fixtures A and B, a new managed window on the AW2724HF joins the workspace shown on the AW, with a free placement naming the AW, and nothing moves on screen.
- [ ] Test first: first launch on fixture A makes the managed windows on each display members of that display's workspace.
- [ ] Test first: a shown window moved by hand within the AW records its new frame and keeps its workspace. A mouse-down over a shown member of the AW's workspace arms a grab, and a free drop that stays on the AW records `.free(droppedFrame, display: AW)` in the AW's workspace.
- [ ] Test first: a window moved from the MacBook to the AW (a settled observation, and a drop with the cursor on the AW) still leaves its workspace as in MVP 02, and the next scan's handling of it is pinned.
- [ ] Test first: a parked window seen centred on the AW away from its park point is re-parked at its own display's corner and keeps its workspace. One seen at its park point on the AW's corner is left where it is.
- [ ] Test first: after A→B, a window parked at the AW's corner and seen at its new corner with its y clamped is neither an escape nor parked twice (`parkedTopLeft` cleared by the display change).
- [ ] Test first: a switch on the MacBook restores and parks only MacBook windows. The AW's windows produce no effect.
- [ ] Test first: a switch on the MacBook to a hidden workspace holding free placements on the AW restores each window inside the MacBook's visibleFrame at the proportionally mapped frame and sets its `display` to the MacBook. The same holds for ⌘Tab to such a parked window, for deleting such a hidden workspace, and for the bring-in while building. The invariants hold after each.
- [ ] Test first: a window of a hidden workspace last shown on the AW parks at the AW's bottom-right corner. ParkingGeometryTests gains rows with the AW as the parking display in arrangements A and B.
- [ ] Test first: on fixture A, ending show all with a switch on the MacBook, with `setBuildMode(true)` and with ⌃⌥⌘N parks the AW's hidden windows on the AW, and the invariants hold after each.
- [ ] Test first: quit with the AW showing E and hidden H last shown on the AW, then relaunch with the same displays. The launch effects park each H window at the AW's corner and give E's windows no effect.
- [ ] Test first: un-minimizing a shown member of the AW's workspace (its left-alone state ends) yields no effect and no `.activateKoko`.
- [ ] Test first (interim): on fixture A, unplugging the AW, and a frame change of the AW with the AW still connected, hide the AW's workspace, park its windows on the main display and keep every member.
- [ ] Test first: InvariantTests has "the checker reports" tests for invariant 8 (a window on a display that is not connected) and for the per-display invariant 4 (a member of the AW's workspace parked, and a window whose `display` is not the display showing its workspace).
- [ ] The main-only tests listed in Notes are replaced by their per-display versions, and the Comments record why.
- [ ] RandomEvents and RandomEngineRun put windows, escapes and pointers on any display. A new guard counter for "a parked window seen on a display stayed in its workspace" fails if no run ever exercises it.
- [ ] The listed docs/spec files state the new rules, the interim behaviours in Notes, and each behaviour's multi-display status.
- [ ] Manual check after install (owner, MacBook plus AW2724HF; recorded in Comments): `scripts/smoke.sh parking` passes in arrangements A and B. A window opened on the AW stays visible after a switch on the MacBook, and `koko state` lists it in the AW's workspace.
- [ ] The typecheck check and the full suite pass.

## Comments

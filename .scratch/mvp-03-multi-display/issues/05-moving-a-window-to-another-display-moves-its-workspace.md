# 05: Moving a window to another display moves its workspace

**What to build:** After Issue 04 windows on every display are members, but a window that changes display still leaves its workspace, as in MVP 02. From this Issue moving a shown window to another display, by Accessibility, by hand or by a drag, moves its membership to the workspace shown there. It never takes the window out of koko (ADR-0010). Line numbers below are from main at 9320820; Issues 02-04 move them.

Crossing by observation:
- `Refresh.leaves` (`WorkspaceState+Observed.swift:243-250`, decided at `:317-318`, carried out as `forgetWindow` at `:189-192`) becomes a member move. A settled, SHOWN tracked window seen centred on a display other than its `TrackedWindow.display` moves to the workspace shown there, at its observed frame, with a free placement on that display.
- The existing gates stay: `isSettled` (`:80`), `windowsBeingMoved` (`:298`), `isAtParkPoint` (`:309-313`) and the Issue 22 drag hold (`:316`). Gone windows are still forgotten.
- A parked window seen on a display stays an escape (Issue 04), never a crossing.
- At relaunch, a shown member found on another display than the one showing its workspace is a crossing too, handled the same way.

Crossing by a drag:
- A drop with the cursor on a display other than the grabbed window's display moves the member to the workspace shown under the cursor, with a free placement at the dropped frame, instead of `forgetWindow` (`Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:59-62`).
- The branch applies to a move (`.moving`) only. A resize (`.resizing`) never changes membership and reaches `moveDividers` (`:72`) as today.

One shared "move member" helper does every move. Extract it from `WorkspaceState+Send.swift:37-45` (the same steps are repeated in `WorkspaceState+Activated.swift:90-97`). It keeps the MemberID, drops the source placements in every configuration, clears the source lastFocused when it named the member, and sets `TrackedWindow.display`. Issue 08's send to another display reuses it.

**Files:** Sources/KokoCore/Workspace/, Sources/KokoCore/Drag/WorkspaceState+Pointer.swift, Tests/KokoCoreTests/, Tests/KokoPlatformTests/, scripts/smoke.sh, scripts/smoke/displays.py, scripts/smoke/kk.py, docs/spec/windows-come-and-go.md, docs/spec/zones-drag-and-snap.md, docs/spec/displays.md

**Blocked by:** 04

**Status:** ready-for-agent

**Notes:**

- A wrong "parked or moved" read here silently changes a window's workspace, and the owner sees it. Every rule gets a test on fixtures A and B before the code.
- The tests that pinned the "leaves its workspace" rule are replaced, not weakened. Owner decisions 1-2 of 2026-11-21 approve this, and the Comments record it: `ObservedTests."a window now centred on another display, with the display configuration unchanged, leaves its workspace"` (line 177), `ObservedTests."a shown window centred on another display stays in its workspace only while at its own park point..."` (line 296, its `stays: false` rows become a membership move), `DropTests."a drop with the cursor on another display takes the window out of its workspace"` (line 125) and the drop-on-another-display cases after it (lines 170, 185, 197 and 214), `DropTests."a free drop that leaves the window's centre off the main display records nothing"` (line 251), and the `leaves` and `dropsOnAnotherDisplay` guard counters in `RandomSequenceTests` (lines 193 and 223). Issue 04's tests of the interim "still leaves" rule are replaced the same way.
- `scripts/smoke/displays.py` is new: an Accessibility move and a drag of a window onto the external join the external's workspace, and a switch on the MacBook leaves the external's windows in place. It runs in arrangements A and B, and displayplacer restores arrangement A in a `finally` block. `smoke.sh` lists it in its usage lines (`scripts/smoke.sh:8-15` after Issue 03).
- Multiple displays: from this Issue moving a window between displays moves its workspace. Zones, snap and the overlay remain main-only. Status after it: core- and Engine-tested on fixtures A and B; `displays` smoke-checked by the owner in A and B; lid closed core-tested only.

- [ ] Test first (SW-20): a settled observation that sees a shown MacBook window centred on the AW moves it to the AW's workspace with the same MemberID and a free placement at its observed frame. Its source placements are gone in every configuration.
- [ ] Test first: the same sighting while the displays are unsettled (a change or a pending re-assert), while koko is moving the window, at its own park point, or while koko's drag holds it changes no membership.
- [ ] Test first: a drag of a MacBook member dropped with the cursor on the AW moves it to the AW's workspace with a free placement at the dropped frame. A drag of an AW member dropped with the cursor on the MacBook moves it to the MacBook's workspace. A resize whose cursor ends on the other display changes no membership.
- [ ] Test first: a relaunch that finds a shown member of the AW's workspace centred on the MacBook moves it to the MacBook's workspace, and the invariants hold.
- [ ] The tests listed in Notes are replaced by their per-display versions, and the Comments record why.
- [ ] Test first: RandomEvents and RandomEngineRun draw crossings by observation and by drop. A new guard counter for "a crossing changed workspace" in RandomSequenceTests fails if no run ever exercises it.
- [ ] docs/spec/windows-come-and-go.md, docs/spec/zones-drag-and-snap.md and docs/spec/displays.md state the crossing rule and its multi-display status.
- [ ] Manual check after install (owner, MacBook plus AW2724HF; recorded in Comments): `scripts/smoke.sh displays` passes in arrangements A and B. A window dragged from the MacBook to the AW stays visible, `koko state` lists it in the AW's workspace, and a switch on the MacBook leaves it in place.
- [ ] The typecheck check and the full suite pass.

## Comments

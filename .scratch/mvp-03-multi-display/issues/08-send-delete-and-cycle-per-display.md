# 08: Send, delete and cycle act per display

**What to build:** Send, delete and cycle stop assuming one desk and act on the target display (Issue 07's `focusedDisplay ?? main`). Line numbers below are from main at 9320820; Issues 02-07 move them.

Send (`sendFrontWindow(toNumber:)`, `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:24-52`):
- The front window is the lastFocused member of the workspace shown on the target display (today `desk.active`, line 26).
- To a hidden workspace: Issue 05's shared member move (extracted from lines 37-45), then a free placement on the window's own display (today `main.id`, line 45). The window parks at the corner of its own display (today `parkPosition(of: window, on: main)`, line 48).
- To a workspace shown on another display E: the same member move, then one `.restore` at the frame mapped proportionally from the source display's visibleFrame into E's (the mapping helper from Issue 04, reused by Issue 07, built on `WorkspaceState+DisplayChange.swift:41-53`). The free placement names E, `TrackedWindow.display` becomes E, and the window stays shown. There is no park and no announcement. Remove Issue 03's refusal ("Workspace n is on another display").
- Focus stays on the source display (owner question 5): the next shown member of the source workspace, else `.activateKoko`, as lines 49-51 do today. `focusedDisplay` stays the source display, so pressing ⌃⌥⌘⇧n again sends the next window from there.
- During show all only membership moves (line 46 today): no park, no restore, no focus.

Delete (`Sources/KokoCore/Workspace/WorkspaceState+Delete.swift`):
- `deleteDestination(of:)` (lines 8-15). For a workspace shown on display D, the destination is previous[D] when it is hidden, else the lowest-numbered hidden workspace (unnumbered last). It is never a workspace shown on another display. For a hidden workspace, the destination is the workspace shown on the target display (today `active`, line 11). The name-prompt guard on line 11 reads previous[main] while ⌃⌥⌘N stays on the main display (until Issue 12). Issue 03's refusal while `workspaces.count <= connected displays` stays. Issue 03's refusal to delete a workspace shown on a non-main display goes.
- `delete(_:)` (lines 26-52). Each member joins the destination with a free placement on its own display, not `main.id` (lines 40-41). Deleting the workspace shown on D switches D alone to the destination with the effects of a switch on D, and the members already on D stay where they are (lines 45-49 today). Deleting a hidden workspace restores its members on the target display, at frames mapped into that display's visibleFrame when they were last shown on another one.
- Every previous and returning entry that names the deleted workspace is cleared (today only `desk.previous`, lines 47 and 50).

DeleteConfirmationModel (`Sources/KokoCore/DeleteConfirmation/DeleteConfirmationModel.swift`):
- It stores the whole shown map when the alert opens, in place of `active` (lines 13 and 22).
- `isCurrent(in:)` (lines 35-37) is false when any display's shown workspace changed while the alert was open.
- The detail (lines 26-29) says "stays on screen" when the workspace is shown on any display or during show all.

Cycle: `cycleZone()` (`Sources/KokoCore/Workspace/WorkspaceState+Cycle.swift:10-29`) reads the workspace shown on the target display, not `desk.active` (line 11).

New workspace and its cancel stay on the main display until Issue 12.

**Files:** Sources/KokoCore/Workspace/WorkspaceState+Send.swift, Sources/KokoCore/Workspace/WorkspaceState+Delete.swift, Sources/KokoCore/Workspace/WorkspaceState+Cycle.swift, Sources/KokoCore/Workspace/, Sources/KokoCore/DeleteConfirmation/DeleteConfirmationModel.swift, Tests/KokoCoreTests/SendTests.swift, Tests/KokoCoreTests/DeleteTests.swift, Tests/KokoCoreTests/DeleteConfirmationModelTests.swift, Tests/KokoCoreTests/CycleZoneTests.swift, Tests/KokoCoreTests/Support/RandomEvents.swift, Tests/KokoCoreTests/RandomSequenceTests.swift, Tests/KokoPlatformTests/EngineDispatchTests.swift, Tests/KokoPlatformTests/EngineEffectsTests.swift, scripts/smoke/displays.py, docs/spec/send-and-hotkeys.md, docs/spec/workspaces.md, docs/adr/0010-a-workspace-per-display.md

**Blocked by:** 07

**Status:** ready-for-agent

**Notes:**

- Owner questions 4 (create a workspace for a display, refuse Delete at workspaces ≤ displays) and 5 (the keyboard stays on the source display after a send) apply. The owner answered on 2026-11-21 with the recommended answer (scope file, "Owner answers, 2026-11-21"); build it.
- A cross-display restore through Accessibility can be clamped by macOS (height 857 on the MacBook, y clamps near the menu bar). Trust the next observation, not the requested frame. The restore goes through the existing pending-move bookkeeping, so the observation taken before it lands keeps the restore's frame (EngineDispatchTests).
- Sending to a workspace shown on the other display moves a window between displays on purpose. The Issue 05 rule ("a settled shown window centred on another display moves to that display's workspace") must see a window that is already a member there and change nothing. A test should pin that the next observation does not move it again.
- Deleting a hidden workspace whose members were last shown on both displays restores them all on the target display. That matches "its windows join the workspace you are looking at"; say so in docs/spec/workspaces.md.
- The delete alert stays where AppKit puts it. Only its wording and its isCurrent check change.
- Multiple displays: send and delete work across displays from this Issue. Status after it: core- and Engine-tested on fixture A; a cross-display send hand-checked by the owner; the delete alert's display not checked (left to AppKit). Lid closed and arrangement B are core-tested only.

- [ ] Test first (SW-20): on fixture A, sending the front MacBook window to the workspace shown on the AW2724HF yields one `.restore` inside the AW's visibleFrame and nothing else for that window. The member moves with its MemberID, the window's display becomes the AW, its visibility is `.shown` at that mapped frame, its free placement names the AW, and focus goes to the next MacBook member.
- [ ] Test first: sending the last shown MacBook window to the AW's workspace yields `.activateKoko` even though the AW still shows windows, and `focusedDisplay` stays the MacBook.
- [ ] Test first: sending a window from the AW to a hidden workspace parks it at the AW's bottom-right corner, with a free placement naming the AW.
- [ ] Test first: after a cross-display send, an observation that sees the window centred on the AW leaves its membership and placement as they are.
- [ ] Test first: during show all a cross-display send moves only membership (no effect).
- [ ] Test first: deleting the workspace shown on the AW is no longer refused (Issue 03's refusal is lifted). It shows previous[AW] on the AW (or the lowest-numbered hidden workspace when previous[AW] is unset or shown elsewhere), with the deleted workspace's members staying on the AW. The MacBook gets no effect.
- [ ] Test first: deleting a hidden workspace moves its members to the workspace shown on the target display and restores them inside that display's visibleFrame. Previous and returning entries that named it are cleared, and the invariants hold.
- [ ] Test first: the delete destination is never a workspace shown on another display (DeleteTests).
- [ ] StatusMenuModelTests and BuildModePanelModelTests still pass unchanged (the refusal at workspaces.count == displays.count).
- [ ] Test first: DeleteConfirmationModel's isCurrent is false when either display's shown workspace changed while the alert was open, and its detail says the windows stay on screen for a workspace shown on the AW.
- [ ] Test first: cycleZone on the AW cycles the AW workspace's zone and leaves the MacBook's windows alone (CycleZoneTests).
- [ ] Test first: EngineDispatchTests: a two-display batch (a cross-display send, then a switch on the MacBook) keeps one pending move per window and dispatches one focus.
- [ ] Test first: RandomEvents draws sends to workspaces shown on another display. A `crossDisplaySends` counter in RandomSequenceTests is expected > 0 for every seed, like the existing `sends` counter.
- [ ] docs/spec/send-and-hotkeys.md and docs/spec/workspaces.md state the per-display send, delete and cycle rules, each with its multi-display status.
- [ ] Manual check after install (owner, MacBook plus AW2724HF in arrangement A; recorded in Comments): ⌃⌥⌘⇧n twice from the MacBook sends two windows to the AW's workspace, both appear on the AW, and the keyboard stays on the MacBook. `scripts/smoke.sh prompts`, `race` and `displays` pass.
- [ ] The typecheck check and the full suite pass.

## Comments

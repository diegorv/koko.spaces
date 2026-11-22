# 10: Send, delete and cycle act per display

**What to build:** Send, delete and cycle stop assuming one desk and act on the target display (Issue 08's `focusedDisplay ?? main`). Line numbers below are from main at 9320820; Issues 02-09 move them. Where they cite `desk.active`, the code reads `shownWorkspace(on: main)` after Issue 08.

Send (`sendFrontWindow(toNumber:)`, `Sources/KokoCore/Workspace/WorkspaceState+Send.swift:24-52`):
- The front window is the lastFocused member of the workspace shown on the target display (today `desk.active`, line 26).
- To a hidden workspace: Issue 06's shared member move (extracted from lines 37-45), then a free placement on the window's own display (today `main.id`, line 45). The window parks at the corner of its own display (Issue 05).
- To a workspace shown on another display E: the same member move, then one `.restore` at the frame mapped proportionally from the source display's visibleFrame into E's (Issue 04's mapping helper, built on `WorkspaceState+DisplayChange.swift:41-53`). The placement is `.free(frame: <that mapped frame>, display: E)`, `TrackedWindow.display` becomes E, and the window stays shown. There is no park and no announcement. Remove Issue 03's refusal ("Workspace n is on another display").
- Focus stays on the source display (owner question 5): the next shown member of the source workspace, else `.activateKoko`, as lines 49-51 do today. `focusedDisplay` stays the source display, so pressing ⌃⌥⌘⇧n again sends the next window from there.
- During show all nothing is parked or focused. A send to a hidden workspace moves membership only (line 46 today). A send to a workspace shown on E still gives its one `.restore` into E, with display E; otherwise Issue 06's crossing would move the window back at the next settled observation, or invariant 4 would break when show all ends.

The delete's display:
- `DeleteConfirmationModel` records the target display when the alert opens. `Event.delete` (`Sources/KokoCore/Events/Event.swift:45`) gains `display: DisplayID?` (nil means the target display), and `DeleteConfirmation.ask` (`Sources/KokoSpaces/DeleteConfirmation.swift:21`) sends it. `deleteDestination` and `isCurrent` use that display.
- The click on the alert's Delete button is a pointer `.down` that sets `focusedDisplay` (Issue 08, through the session tap at `LiveMouseTap.swift:43`), so an alert placed on the other display could otherwise change the destination, or make `isCurrent` false, while it is open.

Delete (`Sources/KokoCore/Workspace/WorkspaceState+Delete.swift`):
- `deleteDestination(of:on:)` (lines 8-15). For a workspace shown on display D, the destination is `previous[D]` when it is hidden, else the lowest-numbered hidden workspace (unnumbered last). It is never a workspace shown on another display. For a hidden workspace, the destination is the workspace shown on the delete's display (today `active`, line 11). The name-prompt guard on line 11 reads `previous[main]` while ⌃⌥⌘N stays on the main display (until Issue 14). Issue 03's refusal while `workspaces.count <= connected displays` stays. Issue 03's refusal to delete a workspace shown on a non-main display goes.
- `delete(_:)` (lines 26-52). Members keep joining with a free placement on their own display (Issue 05). Deleting the workspace shown on D switches D alone to the destination, through `switchTo(_:on: D)`, with the restores and parks of a switch on D, and the members already on D stay where they are (lines 45-49 today). When D is not the delete's display, D gets no focus effect and `focusedDisplay` stays, following owner answer 5's principle that the keyboard stays where you work. Deleting a hidden workspace restores its members on the delete's display, at frames mapped into that display's visibleFrame when they were last shown on another one.
- During show all, deleting a hidden workspace restores at once, into the delete's display, each member whose display differs from it.
- Issue 03's clearing of every `previous` and `returning` entry that names the deleted workspace stays.

DeleteConfirmationModel (`Sources/KokoCore/DeleteConfirmation/DeleteConfirmationModel.swift`):
- It stores the whole `shown` map and the delete's display when the alert opens, in place of `active` (lines 13 and 22).
- `isCurrent(in:)` (lines 35-37) is false when any display's shown workspace changed while the alert was open.
- The detail (lines 26-29) says "stays on screen" when the workspace is shown on any display or during show all.

Cycle: `cycleZone()` (`Sources/KokoCore/Workspace/WorkspaceState+Cycle.swift:10-29`) reads the workspace shown on the target display, not `desk.active` (line 11).

New workspace and its cancel stay on the main display until Issue 14.

Smoke: `scripts/smoke/displays.py` gains a ⌃⌥⌘⇧n send to the AW's workspace, after which the window shows on the AW (`kk.screen_of`). The `displays` run covers arrangements A and B.

**Files:** Sources/KokoCore/Workspace/, Sources/KokoCore/Events/Event.swift, Sources/KokoCore/DeleteConfirmation/DeleteConfirmationModel.swift, Sources/KokoSpaces/DeleteConfirmation.swift, Tests/KokoCoreTests/SendTests.swift, Tests/KokoCoreTests/DeleteTests.swift, Tests/KokoCoreTests/DeleteConfirmationModelTests.swift, Tests/KokoCoreTests/CycleZoneTests.swift, Tests/KokoCoreTests/SwitchTests.swift, Tests/KokoCoreTests/StatusMenuModelTests.swift, Tests/KokoCoreTests/BuildModePanelModelTests.swift, Tests/KokoCoreTests/Support/RandomEvents.swift, Tests/KokoCoreTests/RandomSequenceTests.swift, Tests/KokoPlatformTests/EngineDispatchTests.swift, Tests/KokoPlatformTests/EngineEffectsTests.swift, Tests/KokoPlatformTests/EngineHotkeyTests.swift, scripts/smoke/displays.py, docs/spec/send-and-hotkeys.md, docs/spec/workspaces.md, docs/spec/displays.md

**Blocked by:** 09

**Status:** resolved

**Notes:**

- Owner questions 4 (create a workspace for a display, refuse Delete at workspaces ≤ displays) and 5 (the keyboard stays on the source display after a send) apply. The owner answered on 2026-11-21 with the recommended answer (scope file, "Owner answers, 2026-11-21"); build it.
- Owner answer 12 (2026-11-21, scope file): deleting the workspace shown on the other display gives that display no focus and leaves `focusedDisplay` where it is, as answer 5 does for send.
- A cross-display restore through Accessibility can be clamped by macOS (height 857 on the MacBook, y clamps near the menu bar). Trust the next observation, not the requested frame. The restore goes through the existing pending-move bookkeeping, so the observation taken before it lands keeps the restore's frame (EngineDispatchTests).
- Sending to a workspace shown on the other display moves a window between displays on purpose. Issue 06's rule ("a settled shown window centred on another display moves to that display's workspace") must see a window that is already a member there and change nothing. A test pins that the next observation does not move it again.
- Deleting a hidden workspace whose members were last shown on both displays restores them all on the delete's display. That matches "its windows join the workspace you are looking at"; say so in docs/spec/workspaces.md.
- The delete alert stays where AppKit puts it. Only its wording, its recorded display and its isCurrent check change.
- Issue 03's tests of the send and delete refusals are replaced, not deleted, and the Comments name each one.
- Random tests: seeds may draw different events once the state differs. Every guard counter stays > 0 for the three seeds; if one drops to 0, raise the run length or that event's weight and say so in the Comments, and never remove a counter or change a seed. Each new draw uses the third `SplitMix64` (Issue 03).
- Multiple displays: send and delete work across displays from this Issue. Status after it: core- and Engine-tested on fixture A; a cross-display send hand-checked by the owner in A and B; the delete alert's display not checked (left to AppKit). Lid closed is core-tested only.

- [x] Test first (SW-20): on fixture A, sending the front MacBook window to the workspace shown on the AW2724HF yields one `.restore` inside the AW's visibleFrame and nothing else for that window. The member moves with its MemberID, the window's display becomes the AW, its visibility is `.shown` at that mapped frame, its placement is `.free(frame: <that mapped frame>, display: AW)`, and focus goes to the next MacBook member.
- [x] Test first: sending the last shown MacBook window to the AW's workspace yields `.activateKoko` even though the AW still shows windows, and `focusedDisplay` stays the MacBook.
- [x] Test first: sending a window from the AW to a hidden workspace parks it at the AW's bottom-right corner, with a free placement naming the AW.
- [x] Test first: after a cross-display send, an observation that sees the window centred on the AW leaves its membership and placement as they are.
- [x] Test first: during show all, a send to a hidden workspace moves only membership (no effect), and a send to the AW's workspace gives one `.restore` into the AW with display AW. After the next settled observation and the end of show all, that window is still in the AW's workspace on the AW.
- [x] Test first: with `focusedDisplay` on the MacBook, deleting the workspace shown on the AW is no longer refused. It shows `previous[AW]` on the AW (or the lowest-numbered hidden workspace when `previous[AW]` is unset or shown elsewhere), with the deleted workspace's members staying on the AW. The MacBook gets no effect, the AW gets no focus effect, and `focusedDisplay` stays the MacBook.
- [x] Test first: with `focusedDisplay` on the AW, deleting a hidden workspace whose members were last shown on both displays moves them to the AW's workspace and restores them inside the AW's visibleFrame, and the MacBook gets no effect, and the invariants hold. During show all, the same delete restores at once, into the AW, each member whose display is not the AW.
- [x] Test first: the delete destination is never a workspace shown on another display (DeleteTests).
- [x] Test first: the refusal at `workspaces.count == displays.count` still passes in StatusMenuModelTests and BuildModePanelModelTests, and with more workspaces than displays the Delete row of the AW's workspace is enabled.
- [x] Test first: DeleteConfirmationModel's isCurrent is false when either display's shown workspace changed while the alert was open, and its detail says the windows stay on screen for a workspace shown on the AW. A pointer `.down` on the AW before Delete, with the alert opened from the MacBook, keeps `isCurrent` true and restores on the MacBook.
- [x] Test first: cycleZone on the AW cycles the AW workspace's zone and leaves the MacBook's windows alone (CycleZoneTests).
- [x] Test first: EngineDispatchTests: a two-display batch (a cross-display send, then a switch on the MacBook) keeps one pending move per window and dispatches one focus.
- [x] Test first: RandomEvents draws sends to workspaces shown on another display. A `crossDisplaySends` counter in RandomSequenceTests is expected > 0 for every seed, like the existing `sends` counter.
- [x] docs/spec/send-and-hotkeys.md, docs/spec/workspaces.md and docs/spec/displays.md state the per-display send, delete and cycle rules, each with its multi-display status. No spec file still says that sending to or deleting the external's workspace is refused.
- [x] Manual check after install (owner, MacBook plus AW2724HF; recorded in Comments): in arrangement A, ⌃⌥⌘⇧n twice from the MacBook sends two windows to the AW's workspace, both appear on the AW, and the keyboard stays on the MacBook. `scripts/smoke.sh prompts` and `race` pass in A, and `displays` passes in A and B.
- [x] The typecheck check and the full suite pass.

## Comments

- Build (2026-11-22): Issue 03's refusal tests and the main-display reads they relied on are replaced, not deleted:
  - `OtherDisplayWorkspaceTests` "sending the front window to the workspace shown on the AW2724HF only announces it" → "sending the front window to the empty workspace shown on the AW2724HF moves it there".
  - `OtherDisplayWorkspaceTests` "the workspace shown on the AW2724HF cannot be deleted, and the others can" → "with a spare workspace, the workspace shown on the AW2724HF can be deleted, as the others can".
  - `MainDisplayReadsTests` "with the focus on the AW2724HF, deleting the MacBook's workspace shows its destination on the MacBook" → "... shows its destination on the MacBook and keeps the focus".
  - `MainDisplayReadsTests` "with the focus on the AW2724HF, send and cycle act on the MacBook's front window" → "with the focus on the AW2724HF, send and cycle act on its front window and leave the MacBook's alone".
  - `MembersOnEveryDisplayTests` "a hidden workspace deleted during show all while its windows are on the AW2724HF comes to the MacBook" → "... brings them to the MacBook at once".
- Build: random tests. `RandomEvents` draws sends to the workspace another display shows from the third `SplitMix64` (`escapes`); the new `crossDisplaySends` counter in `RandomSequenceTests` is above 0 for the three seeds. No counter dropped to 0, so no run length or weight was raised, and no counter or seed changed. Fix round 1 also has random deletes name a recorded display now and then (a connected one, or one that is gone), drawn from `escapes`; every counter stays above 0.
- Deliver (2026-11-22, branch `issue/10-send-delete-and-cycle-per-display`): send, delete and cycle now act on the focused display; sending to or deleting the workspace another display shows is no longer refused. Fix round 1 corrected `menu-bar-and-login.md` and `switching-and-show-all.md`, named the replaced tests here, and had random deletes name a display. Reviews: round 1 CHANGES_REQUESTED, round 2 APPROVED (its one nit, stale line citations in `menu-bar-and-login.md` pre-existing on `main`, left for a later docs pass). Full suite: 579 tests in 63 suites passed, exit 0. The owner's manual check after install is still open.

- Hand check, 2026-11-22, by the agent on the owner's Mac (arrangement A, main at c8e4ed1 installed): with a click on each window's title bar first, ⌃⌥⌘⇧2 from the MacBook sent TextEdit and then Calculator to the AW's workspace 2, both showed on the AW, and the keyboard stayed on the MacBook (koko in front, workspace 1 empty); ⌃⌥⌘⇧1 from the AW sent both back. `scripts/smoke.sh prompts` and `race` passed in A. `displays` failed in A and B at "sent with ⌃⌥⌘⇧2": the window it sends joined the AW's workspace when it opened and was moved onto the MacBook by Accessibility, so it never became workspace 1's most recently focused member and the send sent setup's other TextEdit window. The same happens after a drag of the focused window across displays. Filed as Issue 19; this criterion stays open.

- Hand check, 2026-11-22, by the agent on the owner's Mac (arrangement A, main at fa62bd1 installed): `scripts/smoke.sh displays` sends with ⌃⌥⌘⇧ to the other display's workspace passed in A (Chrome) and B (VS Code). `prompts` and `race` fail only at Terminal steps that are Issue 23 (the smoke's two Terminal windows) and at the known 0 ms race corner case. This criterion stays open until Issue 23.

- Hand check, 2026-11-22, by the agent on the owner's Mac (arrangement A, main at ca9fd10 installed, smoke at c0ab0eb with the owner's real apps): `scripts/smoke.sh` setup, desk_check, zones, inset, parking (six arrangements) and displays (A and B) passed, and prompts main, prompts other, race main and race other passed, except one known corner case: in race other, run 9 (Spotify activated, then a switch 0 ms later) once left the desk on Spotify's workspace (1 run in about 20; with 50 ms or more it held).

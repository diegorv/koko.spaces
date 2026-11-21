# 06: Display changes keep each display's workspace

**What to build:** Replace the interim display-change rule of Issues 03-04 with the final one (owner question 3). Today every display change pulls the whole desk onto the new main display: `adoptDisplays` (`Sources/KokoCore/Workspace/WorkspaceState+DisplayChange.swift:20-115`) maps every frame onto main and sets every window's display to main, and `reassertDeskOnNewDisplays` (`:124-152`) restores the active workspace there and parks everything else there. Line numbers below are from main at 9320820; Issues 02-05 move them.

Unplug or lid close:
- The lost display's workspace always goes to `returning[lost]`.
- The survivor keeps its workspace. One exception: a survivor whose workspace has no members takes the lost display's workspace. `previous[survivor]` becomes the survivor's old workspace, as in a switch, and the taken workspace's members are restored at placements mapped into the survivor's visibleFrame. With the lid closed while docked, the MacBook's work then shows on the AW2724HF.
- Otherwise the lost display's workspace hides. Its windows, which macOS has already moved onto the survivor, park at the survivor's corner. Their memberships are kept.
- Windows whose display is gone get their shown and last shown frames mapped proportionally onto the main display's visibleFrame, as `fromOldDisplays` does today (`WorkspaceState+DisplayChange.swift:41-53`), so invariant 6 holds.
- A window whose display is gone takes the main display as its `display` (invariant 8: every tracked window is on a connected display). The forced `windows[key].display = main.id` (`WorkspaceState+DisplayChange.swift:57`) stays only for those windows; a window on a display still connected keeps it.

Replug or lid open:
- The display gets `returning[D]` back, with its windows restored on D.
- If that workspace is shown on another display E (E took it, or you switched E to it since), D still gets it. E then shows previous[E] when it is hidden, else a workspace by the assignment rule.
- If `returning[D]` is gone (deleted), D gets a workspace by the assignment rule.
- This replaces step 1 of Issue 03's assignment rule: `returning[D]` is taken whether or not it has members or is shown elsewhere. A relaunch and an observation-driven fill follow the same step.

Main-display change with the same displays (A↔B):
- Nothing switches. Every display keeps its workspace.
- Frames translate by their own DisplayID's origin shift, or proportionally when that display's size changed. For the AW in A→B that is (-242,-1080)→(0,0). Today every frame goes through `fromOldDisplays` onto main (`WorkspaceState+DisplayChange.swift:41-53`).
- Remove the layout swap (`WorkspaceState+DisplayChange.swift:67-84`). Zone layouts and zone placements keep their DisplayID.

Arrangements (OQ-3, per DisplayID):
- Coming back to a configuration seen before keeps each free placement on its own display when that display is connected. Today a free frame not centred on main is moved onto it (`WorkspaceState+DisplayChange.swift:85-90`).
- Seeding an unseen configuration (`:91-100`): displays still connected keep their zone layouts and placements. A gone display's free placements map proportionally onto main. Its zone layout is copied onto main when main has none in that arrangement, and its zone placements then name main. When main already has a layout, they become free placements at their frames.
- Members a stored arrangement does not place yet get a free placement on their window's display, not on main (`:104-112`).

Re-assert:
- `reassertDeskOnNewDisplays` runs per display. Each connected display restores the members of the workspace it shows and parks its other windows at its own corner.
- It stays deferred while the left button is down (`WorkspaceState+Observed.swift:200-201`). No leaves or escapes run until the displays are settled (`:80`).
- A relaunch with changed displays (`WorkspaceState+Relaunch.swift:22-54`, via `observe`) follows the same rule.
- When the display change parks the focused window (`focusedWindow`), the re-assert ends with the focus effect of a switch on the main display: its workspace's lastFocused shown member, else its lowest-key shown member, else `.activateKoko`. Today the re-assert returns no focus effect (`:124-152`), which was safe only while the focused window always stayed shown. `focusEffect` keeps its rule that the keyboard never stays with a window just parked (`WorkspaceState+Switch.swift:173-177`).

New "display just disappeared" test: macOS moves the lost display's windows onto the survivor in the same scan as the display change. They are parked, never re-membered, at that scan and at the next settled one.

**Files:** Sources/KokoCore/Workspace/, Tests/KokoCoreTests/, Tests/KokoPlatformTests/, scripts/smoke/unplug.py, docs/spec/displays.md, docs/spec/persistence-and-recovery.md, docs/adr/0010-a-workspace-per-display.md

**Blocked by:** 05

**Status:** ready-for-agent

**Notes:**

- Owner question 3 applies. The owner answered on 2026-11-21 with the recommended answer (scope file, "Owner answers, 2026-11-21"); build it.
- `isMain` flips to the AW2724HF when the lid closes. Every rule here keys displays by DisplayID, never by `isMain`. A lid close is a lost display and a main-display change in one observation.
- The "display just disappeared" case is the one Issue 05's "moved to another display moves its workspace" rule can get wrong. Without the settled gate those windows would join the survivor's workspace. The test must use the same scan, then a settled one.
- Until Issue 11, snapping is main-only and reads the main display's layout. In arrangement B the main display is the AW, so a workspace with no layout keyed to the AW has no zones there. Issue 10 closes this gap. Pin it with a test and state it in the spec.
- When a display comes back, macOS may move windows back to the display they last lived on, sometimes after koko's settled scan (`docs/spec/displays.md:267` lists this as unknown). With Issue 05's crossing rule such a late move silently moves a MacBook window into the AW's workspace. Nothing is tuned for it; `unplug.py` detects it (below), and docs/spec/displays.md states the risk in place of the old wording.
- The re-park cap (3 per 60 s) can leave a parked window visible when a dock sends several display changes in a row. It is only logged in MVP 03, not tuned.
- `scripts/smoke/unplug.py` (Issue 03) gains the replug assertions: the external gets its workspace back, and no tracked window changed workspace across the replug (it compares `koko state` membership before the unplug and 10 s after the replug). Its `--lid` variant asserts that the MacBook's work stays visible on the AW with the lid closed, and comes back to the MacBook on lid open.
- docs/spec/persistence-and-recovery.md states that `returning` is saved, so a display unplugged while koko is stopped gets its workspace back at the next launch.
- Multiple displays: display changes are the least hand-tested area. Plug, unplug and lid were never checked by hand before MVP 03. Status after this Issue: core-tested on fixtures A, B and lid closed; unplug and lid smoke-checked by the owner; three displays and identical twins not checked.

- [ ] Test first (SW-20): with the MacBook showing a workspace with members, unplugging the AW while it shows workspace E with windows parks E's windows at the MacBook's corner, keeps E's memberships, keeps the MacBook's workspace shown, and sets returning[AW] to E. Replugging shows E on the AW again with its windows restored inside the AW's visibleFrame.
- [ ] Test first: lid close with the MacBook showing W with windows and the AW showing an empty E makes the AW show W. Lid open gives W back to the MacBook, and the AW goes back to E.
- [ ] Test first: lid close where the AW's workspace has members keeps it on the AW and hides W. Lid open shows W on the MacBook again.
- [ ] Test first: a flap, an unplug then a replug within two observations, with the MacBook showing an empty workspace, ends with each display back on its own workspace, no membership change and `returning` empty.
- [ ] Test first: unplugging the AW while a window of E is focused yields, after the parks, one `.focus` of a MacBook member, or `.activateKoko` when the MacBook shows none.
- [ ] Test first: a relaunch with the AW gone while koko was stopped keeps the MacBook's workspace shown and E in `returning[AW]`; plugging the AW in afterwards gives E back.
- [ ] Test first: "display just disappeared". The lost display's windows, observed on the survivor in the same scan and again at the next settled observation, stay members of their workspace and are parked.
- [ ] Test first: a main-display change A→B switches no workspace. Each window keeps its display, and its frame is translated by its display's origin shift ((-242,-1080)→(0,0) for the AW). B→A gives the original frames back.
- [ ] Test first: seeding an unseen configuration keeps the zone layouts and placements of displays still connected under their DisplayID. The gone display's placements land on main by the rule above.
- [ ] Test first: coming back to a configuration seen before leaves free placements on the AW where they were.
- [ ] Test first: snap in arrangement B reads only a layout keyed to the AW, and a workspace with no AW layout shows no zones there.
- [ ] The DisplayChangeTests that pinned the one-desk rule are replaced, not weakened, and the Comments name them: "the lid closing with the external display becoming main keeps every membership, parks each other window once at its park point and restores the active members on it", "free placements and last shown frames on the display that went away are remapped proportionally onto the new main display" and "another display made main with the same displays connected moves the zone layouts and zone placements onto it". Any other DisplayChangeTests whose expectation changes (likely the two seeding tests and "coming back to a display configuration seen before uses its stored arrangement unchanged") are listed in the Comments with the reason.
- [ ] RandomEvents guard counters for "an unplug hid a shown workspace" and "a replug restored it" fail if no run ever exercises them. The invariants hold after every random display change.
- [ ] docs/spec/displays.md and docs/spec/persistence-and-recovery.md state the final display-change rule, the arrangement-B zone gap until Issue 10, and each behaviour's multi-display status.
- [ ] Manual check after install (owner, MacBook plus AW2724HF; recorded in Comments): `scripts/smoke.sh unplug` passes, the AW's workspace comes back on replug, and no window changed workspace across it. `scripts/smoke.sh unplug --lid` passes, and the MacBook's work stays visible on the AW with the lid closed. `scripts/smoke.sh desk_check` passes after each change.
- [ ] The typecheck check and the full suite pass.

## Comments

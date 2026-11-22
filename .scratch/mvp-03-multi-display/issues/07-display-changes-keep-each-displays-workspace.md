# 07: Display changes keep each display's workspace

**What to build:** Replace the interim display-change rule of Issues 03-04 with the final one (owner question 3). Today every display change pulls the whole desk onto the new main display: `adoptDisplays` (`Sources/KokoCore/Workspace/WorkspaceState+DisplayChange.swift:20-115`) maps every frame onto main and sets every window's display to main, and `reassertDeskOnNewDisplays` (`:124-152`) restores the active workspace there and parks everything else there. Line numbers below are from main at 9320820; Issues 02-06 move them.

Remove the interim rules first: Issue 02's re-key of `shown` and `previous` onto the new main display, Issue 03's interim rules in `adoptDisplays`, and Issue 04's interim step that hides the external's workspace on any display change.

Unplug or lid close:
- Lost displays are taken in their stored `displays` order, and survivors in the new `displays` order, main first. Every lost display's workspace goes to `returning[lost]`.
- A survivor keeps its workspace, with one exception: each survivor whose workspace has no members takes the first lost workspace not yet taken. `previous[survivor]` becomes the survivor's old workspace, as in a switch, and the taken workspace's members are restored at placements mapped into the survivor's visibleFrame. With the lid closed while docked, the MacBook's work then shows on the AW2724HF.
- Every other lost workspace hides. Its windows, which macOS has already moved onto a survivor, park at that survivor's corner. Their memberships are kept.
- A window whose display is gone takes the main display as its `display` (invariant 8: every tracked window is on a connected display). The forced `windows[key].display = main.id` (`WorkspaceState+DisplayChange.swift:57`) stays only for those windows; a window on a display still connected keeps it.
- Displays that appear in the same change are filled after this, by the replug rule below.

Replug or lid open:
- The display gets `returning[D]` back, with its windows restored on D.
- If that workspace is shown on another display E (E took it, or you switched E to it since), D still gets it. E then shows `previous[E]` when it is hidden, else a workspace by the assignment rule.
- If `returning[D]` is gone (deleted), D gets a workspace by the assignment rule.
- This replaces step 1 of Issue 03's assignment rule: `returning[D]` is taken whether or not it has members or is shown elsewhere. A relaunch and an observation-driven fill follow the same step.

Frames, on every display change:
- Each shown frame, last shown frame and free placement on a display that is still connected is translated by that display's origin shift, or mapped proportionally when its size changed. A lid close in arrangement A moves the AW from (-242,-1080) to (0,0); an unplug in arrangement B moves the MacBook from (242,1080) to (0,0). Without this, frames on the AW would sit on no display (invariant 6), and the re-assert would restore E's windows off screen.
- Frames on a gone display map proportionally onto the main display's visibleFrame, as `fromOldDisplays` does today for every frame (`WorkspaceState+DisplayChange.swift:41-53`).

Same displays, new frames (A↔B, a resolution change, a display moved):
- Nothing switches. Every display keeps its workspace and its members, and nothing is parked.
- Frames follow the rule above. For the AW in A→B that is (-242,-1080)→(0,0).
- Remove the layout swap (`WorkspaceState+DisplayChange.swift:67-84`). Zone layouts and zone placements keep their DisplayID.

Arrangements (OQ-3, per DisplayID):
- Coming back to a configuration seen before: arrangements A and B share one configuration ID (the set of display ids), and stored free frames keep the coordinates of the arrangement they were stored in. A stored free frame whose centre is not on its own display now is centred on that display's visibleFrame at its own size, the per-display form of today's `ontoMain` (`WorkspaceState+DisplayChange.swift:85-90`). One whose display is gone maps onto main. Without this, after a lid close in A and a lid open in B a MacBook free placement at (100,100,800,600) would be centred on the AW, and Issue 06 would then move its membership silently.
- Seeding an unseen configuration (`:91-100`): displays still connected keep their zone layouts and placements. A gone display's free placements map proportionally onto main. Its zone layout is copied onto main when main has none in that arrangement, and its zone placements then name main. When main already has a layout, each of its zone placements becomes a free placement on main at its zone's frame in the gone display's visibleFrame, mapped proportionally onto main.
- Members a stored arrangement does not place yet get a free placement on their window's display, not on main (`:104-112`).

Re-assert:
- `reassertDeskOnNewDisplays` runs per display with Issue 04's ownership rule: each connected display D restores every member of its workspace, wherever it is, and parks at D's corner the windows whose display is D and whose workspace is shown on no display. Each window gets at most one effect. After an unplug E's windows have display MacBook; on replug the AW restores them, and the MacBook does not park them.
- It stays deferred while the left button is down (`WorkspaceState+Observed.swift:200-201`). No leaves or escapes run until the displays are settled (`:80`).
- A relaunch with changed displays (`WorkspaceState+Relaunch.swift:22-54`, via `observe`) follows the same rule. With the AW unplugged while koko was stopped, `quit()` put E's windows back on screen (`WorkspaceState+Relaunch.swift:141-145`) and macOS moves them onto the MacBook. Each stays a member of E and is parked at the MacBook's corner, and replugging gives E back with its windows.
- When the display change parks the focused window (`focusedWindow`), the re-assert ends with the focus effect of a switch on the main display: its workspace's lastFocused shown member, else its lowest-key shown member, else `.activateKoko`. Today the re-assert returns no focus effect (`:124-152`), which was safe only while the focused window always stayed shown. `focusEffect` keeps its rule that the keyboard never stays with a window just parked (`WorkspaceState+Switch.swift:173-177`).

New "display just disappeared" test: macOS moves the lost display's windows onto the survivor in the same scan as the display change. They are parked, never re-membered, at that scan and at the next settled one.

**Files:** Sources/KokoCore/Workspace/, Tests/KokoCoreTests/, Tests/KokoPlatformTests/, scripts/smoke/unplug.py, docs/spec/displays.md, docs/spec/persistence-and-recovery.md

**Blocked by:** 06

**Status:** ready-for-agent

**Notes:**

- Owner question 3 applies. The owner answered on 2026-11-21 with the recommended answer (scope file, "Owner answers, 2026-11-21"); build it.
- Owner answer 10 (2026-11-21, scope file): windows never change workspace at a relaunch. Those of a display unplugged while koko was stopped stay in their workspace and park, and come back with it on replug; Issue 06 restores a window of a connected display onto its workspace's display.
- `isMain` flips to the AW2724HF when the lid closes. Every rule here keys displays by DisplayID, never by `isMain`. A lid close is a lost display and a main-display change in one observation.
- The "display just disappeared" case is the one Issue 06's "moved to another display moves its workspace" rule can get wrong. Without the settled gate those windows would join the survivor's workspace. The test must use the same scan, then a settled one.
- Arrangement B gaps, for docs/spec/displays.md: with the swap removed, the MacBook is not main in B, so it has no snapping there until Issue 13. Until Issue 12, snapping is main-only and reads the main display's layout, so in B a workspace with no layout keyed to the AW has no zones there. A state saved in B holds layouts keyed to the AW (from the old swap), so installing this Issue while in B leaves the MacBook in A without a layout until Issue 12: install it while in arrangement A. Pin these with tests and state them in the spec.
- When a display comes back, macOS may move windows back to the display they last lived on, sometimes after koko's settled scan (`docs/spec/displays.md:267` lists this as unknown). With Issue 06's crossing rule such a late move silently moves a MacBook window into the AW's workspace. Nothing is tuned for it; `unplug.py` detects it (below), and docs/spec/displays.md states the risk in place of the old wording.
- The re-park cap (3 per 60 s) can leave a parked window visible when a dock sends several display changes in a row. It is only logged in MVP 03, not tuned.
- `scripts/smoke/unplug.py` (Issue 03) gains the replug assertions: the external gets its workspace back, and no tracked window changed workspace across the replug. It compares each workspace's member window keys from `state.json` before the unplug and 10 s after the replug; `koko state`'s windows carry no window id, so untitled or same-title windows would compare ambiguously. Before the lid closes, its `--lid` variant reads the AW's shown workspace from `state.json`, asserts the branch that applies (the AW takes the MacBook's workspace when its own has no members, else keeps its own), and prints it. It asserts that the MacBook gets its workspace back on lid open.
- docs/spec/persistence-and-recovery.md states that `returning` is saved, so a display unplugged while koko is stopped gets its workspace back at the next launch.
- Random tests: seeds may draw different events once the state differs. Every guard counter stays > 0 for the three seeds; if one drops to 0, raise the run length or that event's weight and say so in the Comments, and never remove a counter or change a seed. Each new draw uses the third `SplitMix64` (Issue 03). The random runs jump between any setups, three displays included (`Tests/KokoCoreTests/Support/RandomEvents.swift:96-103`, `:442`), and the invariants must hold after each.
- Multiple displays: display changes are the least hand-tested area. Plug, unplug and lid were never checked by hand before MVP 03. Status after this Issue: core-tested on fixtures A, B and lid closed; unplug and lid smoke-checked by the owner; three displays and identical twins core-tested only.

- [ ] Test first (SW-20): with the MacBook showing a workspace with members, unplugging the AW while it shows workspace E with windows parks E's windows at the MacBook's corner, keeps E's memberships, keeps the MacBook's workspace shown, and sets `returning[AW]` to E. Replugging shows E on the AW again with its windows restored inside the AW's visibleFrame, each with exactly one restore and no park.
- [ ] Test first: lid close with the MacBook showing W with windows and the AW showing an empty E makes the AW show W. Lid open gives W back to the MacBook, and the AW goes back to E.
- [ ] Test first: lid close where the AW's workspace E has members keeps it on the AW and hides W. Every last shown frame and free placement of E is translated by (+242,+1080), and the invariants hold. Lid open shows W on the MacBook again.
- [ ] Test first: a flap, an unplug then a replug within two observations, with the MacBook showing an empty workspace, ends with each display back on its own workspace, no membership change and `returning` empty.
- [ ] Test first: unplugging the AW while a window of E is focused, with the MacBook's workspace holding members, yields after the parks one `.focus` of its lastFocused (else lowest-key) shown member, or `.activateKoko` when all of them are minimized. With the MacBook's workspace empty, it takes E and there is no focus effect.
- [ ] Test first: a relaunch with the AW gone while koko was stopped keeps the MacBook's workspace shown and E in `returning[AW]`. Every one of E's windows, moved onto the MacBook, stays a member of E and is parked at the MacBook's corner. Plugging the AW in afterwards gives E back with its windows.
- [ ] Test first: "display just disappeared", with the MacBook's workspace holding members. The lost display's windows, observed on the survivor in the same scan and again at the next settled observation, stay members of their workspace and are parked.
- [ ] Test first: a main-display change A→B switches no workspace. Each window keeps its display, and its frame is translated by its display's origin shift ((-242,-1080)→(0,0) for the AW). B→A gives the original frames back.
- [ ] Test first: an AW resolution change keeps E shown with every member, maps its frames proportionally and parks nothing.
- [ ] Test first: laptop plus twin plus twin, to the laptop alone with the laptop's workspace empty: the laptop takes the first lost twin's workspace, the other one hides, each twin gets its `returning` entry, and the invariants hold.
- [ ] Test first: seeding an unseen configuration keeps the zone layouts and placements of displays still connected under their DisplayID. The gone display's placements land on main by the rule above, including a zone placement that becomes a free placement on main at its zone's frame mapped proportionally.
- [ ] Test first: coming back to a configuration seen before leaves free placements on the AW where they were. A lid close in A, then a lid open in B: every free placement is centred on its own display, the invariants hold, and the next settled observation changes no membership.
- [ ] Test first: snap in arrangement B reads only a layout keyed to the AW, and a workspace with no AW layout shows no zones there. A state saved in B with layouts keyed to the AW, after B→A, shows no zones on the MacBook for a workspace with no MacBook layout.
- [ ] The DisplayChangeTests that pinned the one-desk rule are replaced, not weakened, and the Comments name them: "the lid closing with the external display becoming main keeps every membership, parks each other window once at its park point and restores the active members on it", "free placements and last shown frames on the display that went away are remapped proportionally onto the new main display" and "another display made main with the same displays connected moves the zone layouts and zone placements onto it". The interim tests of Issue 02 (the re-key of `shown[main]`), Issue 03 (no `returning` entry on a lid close) and Issue 04 (the interim hide) are replaced by their versions here, and the Comments name each one. Any other DisplayChangeTests whose expectation changes (likely the two seeding tests and "coming back to a display configuration seen before uses its stored arrangement unchanged") are listed in the Comments with the reason.
- [ ] RandomSequenceTests guard counters for "an unplug hid a shown workspace" and "a replug restored it" fail if no run ever exercises them. The invariants hold after every random display change.
- [ ] docs/spec/displays.md and docs/spec/persistence-and-recovery.md state the final display-change rule, the arrangement-B gaps (no zones for a workspace with no AW layout until Issue 12, no snapping on the MacBook in B until Issue 13), that this Issue is installed in arrangement A, and each behaviour's multi-display status. `displays.md:266-267` is replaced.
- [ ] Manual check after install (owner, MacBook plus AW2724HF, starting in arrangement A; recorded in Comments): `scripts/smoke.sh unplug` passes, the AW's workspace comes back on replug, and no window changed workspace across it. `scripts/smoke.sh unplug --lid` passes, and it runs once with the AW's windows moved off it first, so the MacBook's work shows on the AW with the lid closed. The Comments record whether macOS reopened in A or B. `scripts/smoke.sh desk_check` passes after each change.
- [ ] The typecheck check and the full suite pass.

## Comments

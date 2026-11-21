# 23: The spec records the multi-display hand checks

**What to build:** `docs/spec/` says no hand check with several displays is recorded. On 2026-11-21 the owner's Mac (MacBook Air plus the AW2724HF) ran the checks below, recorded in this Issue's Notes. Bring each behavior's multi-display line in `docs/spec/` up to date with what was checked and what was seen, in the spec's own format (a behavior becomes `hand-checked` only for what is listed here), and keep "not checked" for the rest.

**Files:** docs/spec/

**Blocked by:** 22

**Status:** resolved

**Notes:**

Arrangement A: MacBook main at (0,0) 1470×956, AW2724HF above at (-242,-1080) 1920×1080. Arrangement B: AW2724HF main at (0,0), MacBook below at (242,1080). Build of main with Issues 01–21.

- Parking (A, and the six arrangements of `scripts/smoke.sh parking` around the MacBook): no parked window shows on the other display in any arrangement. In B, a parked Finder window sits at the AW2724HF's bottom-right corner and shows on no display (`desk_check`).
- A tracked window moved onto the other display (A, by Accessibility) leaves its workspace, stays visible on that display across switches, and gets no focus border when focused. Moved back onto the main display, it joins the active workspace, is parked by a switch away and comes back with its workspace.
- A drop with the cursor on the other display (A) removes the window from every workspace; it stays where dropped, and dragged back onto the main display it joins the active workspace.
- The name prompt and the build mode panel open on the main display with the pointer on the other display; in build mode no koko panel is on the other display (A).
- The "No workspace 9" HUD appears on the display under the pointer: the AW2724HF with the pointer there, the MacBook with the pointer there (A).
- koko active on an empty workspace (Issue 20): its main menu is in the main display's menu bar (A).
- The Settings window opened for the first time on the AW2724HF (A), not on the main display.
- Main display change A → B → A, twice, with TextEdit in the left zone of workspace 1: the zoned window is re-fitted to the new main display's left zone each time ((0,84,960,996) on the AW2724HF, (0,87,735,803) on the MacBook); `desk_check` passes after each change; snapping into both halves works on the AW2724HF with a drop above its middle; no `effect not carried out` line is logged for any of these changes, nor for the six `parking` arrangements.
- Drag across a display boundary (B): before Issue 22, a tall window dragged so its centre crossed onto the MacBook below left its workspace mid-drag and did not snap; with Issue 22 installed, `scripts/smoke.sh zones` passed three runs out of three in B, TextEdit snapped to (960,84,960,996) and (0,84,960,996) with the focus border, and `zones` and `desk_check` passed again in A.
- Not checked: unplugging and replugging a display (Issue 03), the lid, three displays, the Dock on another display, ⌘Tab to a window on the other display, the delete alert's display, the focus border's coordinates with the AW2724HF main.
- Log noise seen throughout: `effect not carried out: restore of window … (com.apple.calculator): AccessibilityError 0` on restores of Calculator, which has a fixed size; nothing visibly wrong. Record it under the parking and rescue file's failed-move log line.

- [x] Every behavior in the Notes appears in the spec file it belongs to, with the arrangement and date, and is `hand-checked` only where the Notes say it was checked.
- [x] `docs/spec/README.md` and `displays.md` no longer say that no hand check with several displays is recorded, and say which ones are.
- [x] No file outside `docs/spec/` changes.

## Comments

- 2026-11-21, branch `issue/23-the-spec-records-the-multi-display-hand-checks`: the multi-display hand checks from the Notes are recorded in `docs/spec/` (displays, parking, drag, panels, HUD, menu, Settings, README counts); only `docs/spec/` changed. Full suite: exit 0, 225 and 454 tests passed. Review round 1: CHANGES_REQUESTED, fixed; round 2: APPROVED.

# 03: Moving a divider by resizing, on this Mac

**What to build:** nothing, unless a check fails. The owner checks the divider resize with real windows and records the result under Comments. An agent launched on this Issue changes nothing, reports that it is `ready-for-human` and ends blocked.

**Blocked by:** 02, 04

**Status:** resolved

**Notes:**

- Setup: install koko from main with `scripts/install.sh`.
- If a check fails, record it under Comments and stop; the owner decides the follow-up.

**Rules:** SW-24.

- [x] 1. On Halves with two windows, dragging the middle edge of the left window to about 60 % gives 60/40, and the right window follows as soon as the mouse is released.
- [x] 2. Dropping near the middle snaps back to exactly 50/50; dropping at about 42 % stays there.
- [x] 3. Quarters: the top-left window's right edge moves only the top row.
- [x] 4. ⇧ while resizing, or a resize by the screen's edge, unsnaps the window as before, and the other window does not move.
- [x] 5. Switching away and back keeps the new split; another workspace with Halves keeps 50/50.
- [x] 6. With an app that has a minimum width (an Electron app), note what happens when the divider asks it to be narrower.
- [ ] 7. Grabbing the shared edge a few points outside the window being resized (over the neighbour, or over a gap) moves the divider like a grab just inside it (Issue 04). With JankyBorders running this does not hold: Issue 05 is wontfix, and the edge must be grabbed from inside.

## Comments

- 2026-11-19, checked by an agent on this Mac at the owner's request (build installed from main at b1e5a88 with `scripts/install.sh`; one 1920x1080 display, visible frame y 30–967). Drags were real HID mouse events posted with CGEvent (down, 30 dragged steps, up); window frames read with `agent-desktop list-windows` and CGWindowList, layouts from `state.json`. Test windows: TextEdit documents in the empty workspace "Workspace 3", set to Halves or Quarters in build mode and placed by dragging into zones.
  1. Middle edge of the left window from 960 to 1152 px: layout 0.6/0.4, left 0–1152, right 1152–1920. The right window moved 27–33 ms after mouse-up (two timed runs). Same result with the build-mode panel open; the panel then highlights "60 / 40".
  2. Dropped at 943 px (0.491): exactly 0.5/0.5. Dropped at 808 px: 0.4208/0.5792, kept. Also seen: 1302 px (0.678) snapped to 2/3, 1440 px to 3/4.
  3. Quarters with four windows, top-left right edge to 1152 px: zones 0.6/0.4 on the top row only; both bottom windows did not move.
     Corner (top-left window's bottom-right corner to 1300, 600): the right edge snapped to 2/3 and the whole horizontal line moved to 0.6094; all four windows were restored, tiling with no gap or overlap. The left, right, top, bottom order reads naturally.
  4. ⇧ (posted as a flagsChanged event, which is what `CGEventSource.flagsState` reads) with the middle edge from 1440 to 1302 px: the left window became a free placement at 0–1302, the layout stayed 0.75/0.25, the right window did not move. macOS keeps the aspect ratio during a ⇧ resize, so the free window's height also changed (936 to 846). A resize of the right window by its right edge, on the screen's border: free placement at 322 px wide, layout unchanged, left window unchanged. ⇧ was simulated; a physical ⇧ by hand was not tried.
  5. Split at 0.6/0.4, switched to Workspace 1 and back: still 0.6/0.4, both windows at their zone frames. Workspace 1 (Halves) stayed 0.5/0.5.
  6. Obsidian (Electron) in the right zone, divider to 0.8865: Obsidian took 218 px, so it has no minimum width that the 0.1 clamp reaches. An app that refuses: System Settings (fixed width 723 px) in the right zone, divider to 0.75. It stayed 723 px wide at the zone's origin (x 1440) and ran 243 px past the screen's right edge; the left window did not move. As the spec says, this is not handled. In a left zone, the same app would overlap its neighbour instead.
- 2026-11-19, the owner by hand: ⇧ held from before the mouse-down until after the mouse-up on Notes' right edge (Halves, Notes and Terminal). Notes became a free placement at 696x710; the divider and Terminal did not move. With ⇧, macOS keeps the aspect ratio, so a window already as tall as the visible frame cannot grow wider, only shrink. Releasing ⇧ before the mouse is read as a resize without ⇧ (the divider moves), as designed.
- 2026-11-19, the owner reported that a split sometimes came back to the old one after switching away and back. A live log of `state.json` and the window frames showed that several resizes were never recorded: the window resized on screen, koko changed nothing, and the next switch restored the last saved layout. Cause, reproduced with HID events: koko grabs the window whose bounds contain the cursor, but macOS also resizes a window from a few points outside its edge. Grabbing Notes' right edge at x=958 (inside) moved the divider; at x=962 (inside Terminal), Notes grew to 1300 over Terminal and nothing was recorded. The fix is Issue 04; check 7 rechecks it here.
- 2026-11-19, check 7 with the build at e14394f (Issue 04 in): still failing. Notes alone, a free placement at 0,84 960x930; grabbed 2 points outside its right edge, it grew to 1300 on screen and the placement stayed at 960. The window list showed the owner's JankyBorders focus border (`borders`, layer 0, 14 points larger on every side, in front of Notes and resized with it) as the window under the cursor. Fix in Issue 05.
- 2026-11-19, closed by the owner: checks 1–6 pass. Check 7 holds only without JankyBorders; with it, Issue 05 is wontfix and the edge must be grabbed from inside the window being resized. Issue 04 is checked by its tests only, not with real windows.

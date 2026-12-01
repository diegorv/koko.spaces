# 01: The drag tracker's border skip is tested through the Engine and written in the specs

**What to build:** Tests through the pointer service and the Engine, and the spec text, for the drag tracker skipping the focus border. The skip itself is on `main`: e908484b merged the Issue 05 draft (option 3), so the border is a layer-0 panel ordered directly below the window it outlines, and the drag tracker passes over the panel's window id. That commit tested the skip only in the core functions. Nothing yet checks that a press through the real pointer service, with the composition root's kind of closure set, arms the right window, and the specs still describe the border as an overlay above the normal layer. See `../spec.md`, "The drag tracker skips the border's window" and "What is on `main`".

Already on `main` (e908484b), not to be rebuilt:
- `windowUnderCursor` and `windowsNearCursor` take `skipping: Set<UInt32>` (`Sources/KokoCore/Drag/WindowUnderCursor.swift:14-31`).
- `PointerService.skippedWindows`, a closure returning the ids to skip, empty by default (`Sources/KokoPlatform/Pointer/PointerService.swift:41-43`). It is read at mouse-down only (`:174-183`). Drag steps and mouse-up find the grabbed window and the resize candidates again by window id and pid (`:201-238`), so the border's id never comes up there.
- `FocusBorder.windowNumber`, nil before the panel was first shown (`Sources/KokoPlatform/ZoneOverlay/FocusBorder.swift:78-81`; Issue 00, E2). An empty skip set until then is harmless: no border is on screen yet.
- The wiring in the composition root (`Sources/KokoSpaces/KokoSpacesApp.swift:69`). It has no test, and none is asked for here: the composition root is not under test anywhere.

What is left:
- Engine pointer tests with fakes (`Tests/KokoPlatformTests/EnginePointerTests.swift`), driving `FakeMouseTap` into a real `PointerService` and Engine, with the border as an entry of `FakeWindowSystem` (a row of an app with `isKoko: true`, or `onScreenWindowListOverride`) and `pointer.skippedWindows` set to its id. Prior art in the same file: `a mouse-down grabs the frontmost window under the cursor in the CoreGraphics window list` (line 85) for a press that arms, and `halvesEngine()`, `resizeNotes(grabbedAt:to:shift:)` and `expectSplit(at:in:)` with `a resize grabbed 2 points outside a zoned window's shared edge, over its neighbour, moves the divider` (line 328) for a resize from the ring.
- The zone-resize spec's paragraph on what a mouse-down over koko's panels grabs (`docs/spec/zone-resize.md`, "koko's own panels are never grabbed", line 136). It names the focus border among the panels above the normal layer, which has been wrong since e908484b.
- The drag-and-snap spec's paragraph on windows koko does not manage (`docs/spec/zones-drag-and-snap.md:125`). It says a normal-layer window koko does not track is not passed over, and the focus border is now the one exception (user story 41 of `../spec.md`). Its JankyBorders entry under Not covered (line 222) stays as written: it is about another app's border.
- Doc comments that say the border sits directly *above* its window, where it sits below: `Sources/KokoCore/Drag/WindowUnderCursor.swift:7-8` and `Sources/KokoPlatform/Pointer/PointerService.swift:41-42`. Comment-only changes.

The behaviour is already implemented, so the new tests are regression tests that must pass. Each one must still be seen failing once without the skip, so it cannot pass while the skip is broken: run it with `pointer.skippedWindows` left at its default `{ [] }` (or, for the Settings test, with the Settings window's id put in the skip set), see it fail, then restore it. Record both runs in the Comments.

No `E2E:` line: this Issue changes no behaviour on the desk. The live drags through the border (zones-01, zones-02) are Issue 02's, since live e2e cannot find the border at layer 0 until Issue 02 lands. Issue 05's Comments record the owner's hand check of the draft: a press on the focused window's title bar armed koko's drag and snapped it, and a drag from the border's ring resized the window and moved the zone divider.

**Files:** Tests/KokoPlatformTests/EnginePointerTests.swift,docs/spec/zone-resize.md,docs/spec/zones-drag-and-snap.md,Sources/KokoCore/Drag/WindowUnderCursor.swift,Sources/KokoPlatform/Pointer/PointerService.swift

**Blocked by:** none

**Status:** ready-for-agent

Done in e908484b:
- [x] Core test: a skipped layer-0 entry in front of a tracked window covering the same point is passed over, and the window under the cursor is the tracked window (`` WindowUnderCursorTests.`a skipped window in front of the outlined window is passed over` ``, `Tests/KokoCoreTests/WindowUnderCursorTests.swift:68`).
- [x] Core test: a press in the ring just outside the tracked window's edge, with the border's entry in front, still finds that window as the resize candidate (`` WindowUnderCursorTests.`a press in the ring just outside the outlined window's edge still finds it as a resize candidate` ``, line 72).
- [x] The border model carries the outlined window's id (`` FocusBorderModelTests.`the focused window placed in a zone is outlined at its shown frame, with its window id` ``).

Left:
- [ ] Engine pointer test: with the border's entry in the fake window list in front of the focused zoned window, covering the press point, and its id in `pointer.skippedWindows`, a mouse-down on that window arms that window's drag (`engine.state.drag` is `.armed` with its key). The entry sits in front, not directly below as option 3 orders it, so that a press inside the window reaches the border first: below the window, only its ring is exposed, and the next test covers that. Seen failing with the skip set empty.
- [ ] Engine pointer test, the ring: on `halvesEngine()`, the border entry is Notes' left-half frame outset by `FocusBorderSettings.defaultWidth` on every side, listed directly below Notes and in front of Terminal, as option 3 orders it, with its id skipped. A mouse-down at (758, 500), in the ring over Terminal, arms a drag of Terminal at once, the window under the cursor with the border passed over. A resize of Notes then moves the divider (`expectSplit`). Seen failing with the skip set empty: the border is then the window under the cursor and nothing arms at mouse-down.
- [ ] Engine pointer test: a press over another koko layer-0 window that is not the border (the Settings window: an `isKoko: true` app's layer-0 window in front of a tracked member, its id not skipped) arms nothing, with the border's id in the skip set. It guards against a pid filter, which would grab the member underneath. Seen failing with the Settings window's id put in the skip set.
- [ ] The existing `WindowUnderCursorTests`, `DragTrackerTests` and `EnginePointerTests` pass unchanged.
- [ ] `docs/spec/zone-resize.md`, "koko's own panels are never grabbed": the focus border leaves the list of panels above the normal layer. The paragraph says the border is a normal-layer (layer 0) window ordered directly below the window it outlines, so only its ring outside that window's edge is exposed, and the drag tracker skips it by its window id: a press on the ring grabs the window beneath it or resizes the outlined window from outside its edge. koko's Settings and setup windows are not skipped and still arm nothing. The evidence names the new Engine tests and the two core tests above, and the source lines of the skip and its wiring.
- [ ] `docs/spec/zones-drag-and-snap.md:125`: the sentence on normal-layer windows koko does not track names koko's own focus border as passed over by its window id, with the same evidence.
- [ ] Every `WindowUnderCursor.swift`, `PointerService.swift`, `FocusBorder.swift` and `FocusBorderModel.swift` line reference in those two spec files points at the current code. e908484b shifted them: in zone-resize.md, lines 74, 106, 130, 138 and 162; in zones-drag-and-snap.md, lines 127, 169, 177, 185, 193 and 266.
- [ ] The doc comments in `WindowUnderCursor.swift:7-8` and `PointerService.swift:41-42` say the border sits directly below the window it outlines.
- [ ] Multi-display: the core tests and the new Engine tests use one display (the `laptop` fixture), and the zone-resize evidence says so. Nothing in the skip looks at displays, since it filters by window id before any geometry. No hand check on the second display is recorded for a press through the border or its ring: Issue 00's E6 covered the ordering and the frame on the AW2724HF, not drags.

## Comments

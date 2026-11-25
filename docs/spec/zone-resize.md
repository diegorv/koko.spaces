# Resizing zoned windows

When you resize a window by dragging its edge with the mouse, koko notices once you drop it. If the window sits in a zone and you dragged an edge it shares with another zone, the whole divider moves: every zone along that line changes, the windows in those zones follow, and the new split becomes the zone layout of the workspace, on whichever display shows it. An outer edge, a resize with ⇧, or a resize of a free window gives the window a free placement instead. Dragging a window onto a zone is covered in [Zones: drag and snap](zones-drag-and-snap.md).

## Behaviors

### Resizing a zoned window by a shared edge moves the divider

`core` · `tested` · `hand-checked`

When you drag the edge of a zoned window that lies inside the zone layout (not on the border of the visible frame) and drop it without ⇧, koko moves that edge's divider to where you dropped the edge. On Halves, dragging the left window's right edge to 62 % makes the split 0.62/0.38. The window keeps its zone, every zone keeps its id, and no placement or seat changes. koko moves nothing while you drag (only macOS resizes the window you hold). The other windows follow only after you release the mouse (the hand check saw the neighbour move 27–33 ms after mouse-up).

Evidence: `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:95-99`, `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:119-150`, `` ZoneResizeTests.`resizing the middle edge of Halves to 62 percent moves the split and restores both windows` `` (on the main fixture and on the AW2724HF of arrangement A), `` EnginePointerTests.`a resize grabbed 2 points outside a zoned window's shared edge, over its neighbour, moves the divider` ``; hand check: `.scratch/zone-resize/issues/03-divider-resize-on-this-mac.md` check 1.

### A divider is the whole line, not one zone edge

`core` · `tested` · `hand-checked`

The divider is every zone edge on the same line that overlaps the grabbed edge end to end, grown until no more edges overlap. Zones on the near side keep their origin and change size. Zones on the far side keep their far edge. A zone that only touches the line at a corner does not change. In practice:

- Thirds: the left window's right edge moves the first line only; the right third does not change.
- Quarters: the top-left window's right edge moves only the top row's line.
- Priority: the large left window's right edge moves both right zones. The top-right window's bottom edge moves only the line between the two right zones.
- Horizontal lines work the same way: the top edge of the bottom-right quarter moves the right column's line only.

Evidence: `Sources/KokoCore/Zones/ZoneGeometry+Divider.swift:53-80`, `Sources/KokoCore/Zones/ZoneGeometry+Divider.swift:91-102`, `` ZoneDividerTests.`moving a zone edge moves every zone on its divider and keeps the layout a tiling` ``, `` ZoneResizeTests.`resizing the right edge of the top-left quarter moves only the top row` ``, `` ZoneResizeTests.`resizing the right edge of Priority's large zone moves both right zones` ``, `` ZoneResizeTests.`resizing the top edge of a stacked quarter restores every window in the changed zones` ``; hand check: check 3 (Quarters).

### The magnet pulls the divider to halves, thirds and quarters

`core` · `tested` · `hand-checked`

A dropped edge within 0.02 of the visible frame (on the axis you resized) of 1/4, 1/3, 1/2, 2/3 or 3/4 snaps to that value. Anywhere else, the divider stays exactly where you dropped it. Dropping the middle edge of Halves at 49 % gives 50/50 again: the resized window is put back to its zone and its neighbour is not touched, because its zone did not change.

Evidence: `Sources/KokoCore/Zones/ZoneGeometry+Divider.swift:13-26`, `Sources/KokoCore/Zones/ZoneGeometry+Divider.swift:89`, `Sources/KokoCore/Drag/DragTuning.swift:21`, `` ZoneDividerTests.`moving a zone edge moves every zone on its divider and keeps the layout a tiling` `` (0.49 → 0.5, 0.34 → 1/3, 0.42 kept), `` ZoneResizeTests.`a middle edge dropped at 49 percent snaps back to the half and restores the resized window` ``; hand check: check 2.

### No zone gets narrower than a tenth of the screen

`core` · `tested`

The divider stops where the narrowest zone on either side of it reaches 0.1 of the visible frame on that axis (about 151 pt of width or 95 pt of height on the test display). It stops at that limit instead of refusing the move: dropping the middle edge of Halves at 97 % gives 0.9/0.1. The magnet applies first, then this limit. Only the zones count. A window whose app will not shrink that far is not handled (see Not covered). If a stored layout already has a zone on the divider narrower than that (no built-in template does; only a damaged or hand-edited state could), the divider does not move at all and the resized window is put back to its zone.

Evidence: `Sources/KokoCore/Zones/ZoneGeometry+Divider.swift:9-11`, `Sources/KokoCore/Zones/ZoneGeometry+Divider.swift:82-89`, `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:115-121`, `` ZoneDividerTests.`moving a zone edge moves every zone on its divider and keeps the layout a tiling` `` (0.97 → 0.9, 0.02 → 0.1), `` ZoneDividerTests.`a divider whose zones are already under the minimum side stays where it is` `` (geometry only; no drop test)

### The windows of the changed zones follow

`core` · `tested` · `hand-checked`

After the divider moves, koko puts the resized window back to its new zone frame. That includes any edge you also dragged on the border, which snaps back. Every other window of the active workspace placed in a zone whose rect changed is restored to its new zone frame too, including several windows stacked in one zone. A zone keeps its accordion mark, and the windows of an accordion zone go to their accordion frames in the new rect (see [Zones, dragging and snapping](zones-drag-and-snap.md#an-accordion-zone)); multiple displays as in that spec. Windows in zones that did not change are not touched. A left-alone window (minimized, in native fullscreen, or of a hidden app) in a changed zone is not moved, and keeps its zone placement.

Evidence: `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:123-143`, `` ZoneResizeTests.`a divider moved by the inner edge of a window in an accordion zone lays its stack out in the new rect` `` (the main fixture and the AW2724HF of arrangement A), `` ZoneResizeTests.`resizing the top edge of a stacked quarter restores every window in the changed zones` ``, `` ZoneResizeTests.`a left-alone window in a changed zone is not restored` ``, `` ZoneResizeTests.`resizing the right edge of the top-left quarter moves only the top row` ``; hand check: checks 1 and 3.

### A corner resize can move two dividers

`core` · `tested` · `hand-checked`

When you drag a corner, each moved edge is handled in the order left, right, top, bottom, each on the layout the previous one left. On Quarters, dragging the top-left window's bottom-right corner first moves the top row's line. The bottom edge's line then overlaps the bottom-right quarter's top edge too, so the whole middle line moves and all four windows are restored. An outer edge moved in the same drag is ignored: the window goes back to its zone, and only the interior edge's divider moves.

Evidence: `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:105-121`, `` ZoneResizeTests.`a corner resize moving two interior edges moves both dividers, the vertical one first` ``, `` ZoneResizeTests.`a corner resize moving one interior and one outer edge moves the divider and ignores the outer edge` ``; hand check: check 3 (corner).

### Resizing by an outer edge makes the window free

`core` · `tested` · `hand-checked`

An edge that lies on the border of the visible frame (the screen's edge, the menu bar, the Dock side) has no divider. When only such edges moved, the window gets a free placement at the frame you dropped it at, the zone layout does not change, and no other window moves. Like a ⇧-drop, in build mode on the build display it removes the app's seat unless another window of the app still sits in a zone of the workspace; outside build mode it changes no seat. On the Full template every edge is on the border, so any resize of a window there makes it free.

Evidence: `Sources/KokoCore/Zones/ZoneGeometry+Divider.swift:53-55`, `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:115-121`, `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:77-80`, `` ZoneResizeTests.`a resize by an outer edge makes a free placement and leaves the layout as it was` ``, `SeatsTests."in build mode, snapping the app's window to another zone moves its seat; a shift-drop or an outer-edge resize removes it unless another window of the app is in a zone"`, `SeatsTests."choosing a template moves each seat to the new zone that overlaps its old one most, and a divider move keeps the seats"` (the divider move), `` ZoneDividerTests.`an edge on the border of the visible frame has no divider to move` ``; hand check: check 4.

### Resizing with ⇧ makes the window free

`core` · `tested` · `hand-checked`

If ⇧ is held when you drop a resize, the window gets a free placement at the dropped frame, even on a shared edge. The layout and the other windows do not change. Only the ⇧ state at the drop counts: releasing ⇧ before releasing the mouse moves the divider as usual. macOS itself keeps the aspect ratio during a ⇧ resize, so a window already as tall as the visible frame can only shrink, not widen (owner's hand check). koko reads ⇧ about every 1/30 s from the first drag event until mouse-up, so a ⇧ change in the last moment before the drop may be missed.

Evidence: `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:16-29`, `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:72`, `Sources/KokoPlatform/Pointer/PointerService.swift:112-141`, `` ZoneResizeTests.`a middle-edge resize with shift held makes a free placement and leaves the layout as it was` ``, `` EnginePointerTests.`with ⇧ held, a resize grabbed outside the edge is a free placement of the resized window` ``; hand check: check 4 and the owner's comment of 2026-11-19 (⇧ by hand, and release before mouse-up).

### Resizing a free window

`core` · `tested`

Resizing a window that has a free placement records a free placement at the new frame. No other window moves and no zones show.

Evidence: `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:94-103` (no zone placement → no divider), `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:77-80`, `` DropTests.`a resize makes a free placement at the new frame and never shows the zones` ``

### The new split is kept for that workspace on that display

`core` · `untested` · `hand-checked`

The moved divider replaces the one zone layout of the active variant of the workspace that owns the resized window, shown on that window's display, in the current display configuration, so the new split follows that workspace to the other display, and comes back with that variant after ⌃⌥⌘L goes to another one and back (`VariantTests."the divider of each variant comes back with it"`). Members placed in a zone are matched by zone id, whatever display their placement names (`ZoneResizeTests."a resize in a workspace whose members were placed from the AW2724HF moves the divider and restores both windows"`). Like every other change, it is saved right away (see [Persistence and recovery](persistence-and-recovery.md)). Switching away and back puts the windows at the new split, because zone frames are always computed from the stored layout. Other workspaces keep their layouts even when they use the same template, and the template itself never changes. In build mode, the template picker shows a template as current only when the new layout equals it exactly (see [Build mode and templates](build-mode-and-templates.md)).

Evidence: `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:150`, `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:163-168`, `Sources/KokoCore/RuntimeState/RuntimeStateChange.swift:15-21`, `Sources/KokoCore/BuildMode/BuildModePanelModel.swift:36`, `` ZoneResizeTests.`another workspace with the same template keeps its layout` `` (other workspace only; no test switches back after a divider move); hand check: check 5, and check 1 ("the panel then highlights 60 / 40").

### Moving a divider works in build mode too

`corner case` · `untested` · `hand-checked`

The resize rule does not depend on build mode: a resize by a shared edge moves the divider in build mode just as outside it. The zones drawn in build mode follow the new layout, because the overlay is computed from the state.

Evidence: `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:53` (only show all is excluded), `Sources/KokoCore/Drag/ZoneOverlayModel.swift:27-39`; hand check: check 1 ("Same result with the build-mode panel open").

### How koko tells a resize from a move

`core` · `tested`

After mouse-down, the first drag event (or the mouse-up itself) that shows the window's width or height changed by more than 2 pt makes it a resize. The window's frame during the drag is read from the CoreGraphics window list, not from Accessibility. A change of the origin by 4 pt or more at the same size makes it a move. Dragging a left or top edge changes both origin and size, which counts as a resize. Once a drag is a move it stays a move even if the size changes later, so it can snap but never moves a divider. A click with no movement changes nothing. Zones never show during a resize (outside build mode).

Evidence: `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:30-33`, `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:172-199`, `Sources/KokoPlatform/Pointer/PointerService.swift:180-186`, `Sources/KokoCore/Drag/ZoneOverlayModel.swift:20-32`, `` EnginePointerTests.`the grabbed window's frames during a drag come from the CoreGraphics window list` ``, `` DragTrackerTests.`a drag stays armed under 4 pt, moves from 4 pt at the same size, and resizes when the size changes` ``, `` DragTrackerTests.`a moving drag stays moving when the size changes later` ``, `` DragTrackerTests.`a click without a move changes nothing` ``, `` ZoneOverlayModelTests.`no zones show before a drag moves or while it resizes` ``

### Which edges count as moved, and where the divider goes

`corner case` · `tested`

An edge counts as moved when it ended more than 2 pt away from where it was at mouse-down. Which zone edge it is comes from the window's zone, not from where the window was, and the divider goes to the window's dropped edge (not by the distance dragged). So a window that was not exactly at its zone frame, for example 4 pt narrower, still moves the divider to where its edge was dropped.

Evidence: `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:102-112`, `` EnginePointerTests.`a resize grabbed in the gap between two zoned windows is the resized window's` ``

### A resize that ends where it started makes the window free

`corner case` · `untested`

If you resize a zoned window and bring every edge back to within 2 pt of where it started before dropping, no edge counts as moved. The drop is then treated like an outer-edge resize: the window gets a free placement at the dropped frame, which looks the same on screen but is no longer in its zone.

Evidence: `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:130-137`, `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:95-104`

### Which window a resize grabs

`core` · `tested`

At mouse-down koko takes the topmost normal-layer (layer 0) window under the cursor from the CoreGraphics window list. It arms a drag only when that window is a shown, not left-alone member of a workspace some display shows, and never during show all. macOS also lets you resize a window from a few points outside its edge, where the cursor is over the neighbour or a gap. For that, koko also notes every layer-0 window within 6 pt of the cursor. While the window under the cursor keeps its size (or there is none), the first of those windows whose size changes by more than 2 pt takes over the grab, as if the mouse-down had started on it, with ⇧ carried over. This switch happens at most once per drag. A move changes no size, so it never switches. If the window that takes over is not one koko may grab (not tracked, parked, left alone or of another workspace), the drag is dropped and the resize records nothing. No hand check with real windows passed for this: check 7 failed because of a focus-border app (see Not covered), and Issue 03 records Issue 04 as checked by its tests only.

Evidence: `Sources/KokoCore/Drag/WindowUnderCursor.swift:13-24`, `Sources/KokoPlatform/Pointer/PointerService.swift:171-179`, `Sources/KokoPlatform/Pointer/PointerService.swift:197-230`, `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:183-194`, `` WindowUnderCursorTests.`the windows near the cursor are the layer-0 windows within the resize margin, front to back` ``, `` EnginePointerTests.`a resize outside the edge that the window list shows only from a later drag is the resized window's` ``, `` EnginePointerTests.`a grab switches to a resized window at most once per drag` ``, `` EnginePointerTests.`a move started 2 points outside a neighbour's edge stays a move of the window under the cursor` ``, `` DragTrackerTests.`a mouse-down during show all, over the bare desktop or over a window koko does not track does not arm` ``

### koko's own panels are never grabbed

`corner case` · `tested`

The zone overlay, the focus border, the HUD, the build-mode panel and the name prompt sit above the normal window layer, so a mouse-down over them grabs the window beneath. The setup window is a normal window, but koko never tracks its own windows, so a mouse-down over it arms nothing. koko's focus border is not drawn while a drag is under way (see [Focus border](focus-border.md)).

Evidence: `Sources/KokoCore/Drag/WindowUnderCursor.swift:14`, `Sources/KokoPlatform/ZoneOverlay/FocusBorder.swift:36-38`, `Sources/KokoPlatform/ZoneOverlay/ZoneOverlay.swift:32`, `Sources/KokoPlatform/HUD/LiveHUD.swift:58`, `Sources/KokoSpaces/BuildModePanelController.swift:58`, `Sources/KokoSpaces/NamePromptController.swift:88`, `Sources/KokoSpaces/SetupWindowController.swift:52-59`, `Sources/KokoCore/Eligibility/Eligibility.swift:56`, `Sources/KokoCore/Drag/FocusBorderModel.swift:15`, `` FocusBorderModelTests.`no border while a drag is armed or moving` ``, `` WindowUnderCursorTests.`the window under the cursor is the topmost layer-0 window containing the point` `` (a layer-25 panel is passed over)

### A resize cut short by show all or a switch records nothing

`safety` · `untested`

If show all is on, or a switch has parked the window, when you release the mouse, the drop changes nothing: no divider moves and no free placement is recorded. The same holds when the window has closed by then. The drop does not look at whether the grabbed window became left alone (for example minimized) during the drag.

Evidence: `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:53-57`; the move version is tested by `` DropTests.`a drop after a switch parked the grabbed window changes nothing` ``, no test does it with a resize.

## Not covered

- Neighbours following live while you drag. They move only after you release the mouse; until then the resized window overlaps its neighbour or leaves a gap. (Why: the drop rule runs at mouse-up only, `.scratch/zone-resize/spec.md` Solution.)
- An app that refuses the new size (a minimum or fixed width). Its window stays at its own size at the zone's origin, overlapping its neighbour or running off the screen; System Settings ran 243 px past the screen's right edge in the hand check. koko now says so on the HUD when the window comes back larger than the frame it asked for (see [A window that does not fit its zone](zones-drag-and-snap.md#a-window-that-does-not-fit-its-zone)), and still does not reconcile the layout. (Why: not handled by decision, `.scratch/zone-resize/spec.md` Implementation Decisions; Issue 03 check 6; the report is daily-workflow-gaps Issue 17.)
- Grabbing the edge from just outside the window while a focus-border app such as JankyBorders runs. The resize happens on screen but koko records nothing, and the next switch puts back the old layout or frame. Grab the edge from inside the window instead. (Why: Issue 05 wontfix. The border is a layer-0 window of another app, 14 pt larger than the window on every side, so a mouse-down just outside the edge lands on the border, which koko does not track; the border is resized along with the window, so the grab never switches.)
- Resizes that do not come from a mouse drag: an app resizing itself, or keyboard and Accessibility window tools. They move no divider and change no placement. (Why: out of scope, `.scratch/zone-resize/spec.md`; OQ-12 in `docs/decisions/open-questions.md`.)
- Moving a divider with the keyboard or from the build-mode panel. (Why: out of scope, `.scratch/zone-resize/spec.md`.)

## Multiple displays

- Divider resize works on every display. The display is the resized window's own (`TrackedWindow.display`), not the one under the cursor; it cannot change while the button is down, because koko's drag holds the window (`WorkspaceState+Observed.swift:366`). The dropped edge is measured as a fraction of that display's visible frame, the layout of the workspace that owns the window changes, and the shown, not left-alone members of that workspace in the changed zones are restored in that visible frame (`WorkspaceState+Pointer.swift:95-99`, `:119-168`). The 0.1 minimum zone and the 0.02 magnet are fractions, so they are a little larger in points on the 1920-wide AW2724HF than on the MacBook. Status: core-tested on arrangement A (every `ZoneResizeTests` case that takes a desk runs on the main fixture and on the AW2724HF; `` ZoneResizeTests.`a workspace snapped on the MacBook, switched onto the AW2724HF and resized there by an inner edge moves its divider there` ``; `` MainDisplayReadsTests.`a resize by an edge of a zoned window moves the divider on the AW2724HF and on the MacBook` ``) and Engine-tested (`` EnginePointerTests.`on arrangement A a divider moved on the AW2724HF emits restores inside its visible frame only` ``). Hand check on the AW2724HF: the owner's, in MVP 03 Issue 16's Comments. Three or more displays: not checked.
- A resize dropped with the cursor over another display changes no membership at the drop (MVP 03 Issue 06): it moves a divider or records a free placement on the window's own display; a resize that is no divider move and leaves the window's centre on the other display moves it at the drop to the workspace shown there (`WorkspaceState+Pointer.swift`, `drop`). This happens when an edge is dragged across the y=0 seam between the AW2724HF and the MacBook. The other display's layout and windows do not change. Core-tested only: on arrangements A and B (`CrossingDisplaysTests."a resize whose cursor ends on the AW2724HF changes no membership at the drop"`) and with a divider on the AW2724HF (`` ZoneResizeTests.`a bottom edge of the AW2724HF's top-left quarter dragged past the seam onto the MacBook moves the AW2724HF's divider only` ``). No hand check.
- A free placement from a resize is recorded only when the dropped frame's centre is on the window's own display (`WorkspaceState+Pointer.swift:100`). Tested only for a move (`` DropTests.`a free drop that leaves the window's centre off the main display records nothing` ``). No hand check with multiple displays recorded.
- A divider move changes only the current display configuration's arrangement. A configuration seen for the first time starts from the outgoing configuration's layout, so a split moved before plugging in a new set of displays carries over; after that, the configurations change independently (`WorkspaceState+DisplayChange.swift:108`, see [Displays](displays.md)). Core-tested for a divider moved on the AW2724HF in arrangement A, then the lid closed and opened (`` DisplayChangeTests.`a divider moved on the AW2724HF in arrangement A is kept in the lid-closed layout seeded from it and in arrangement A's after the lid opens` ``). No hand check with multiple displays recorded.
- The windows-near-cursor list and the grab switch use global coordinates and do not look at displays (`WindowUnderCursor.swift:20-24`). At a display boundary the switch can land on a window of the other display. That window is a member of the workspace shown there, so the resize goes on as a resize of that window, on its display, the same as resizing it from inside (`WorkspaceState+Pointer.swift:11`, `:183-194`). No test switches the grab across displays. No hand check with multiple displays recorded.
- The random-sequence tests (`RandomSequenceTests`, `Tests/KokoCoreTests/Support/RandomEvents.swift:347-384`) mix resizes, ⇧ changes and drops with display plugs and unplugs, but they check only the global invariants, not the zone layout or the divider.

## Fixed values

| Value | What it controls | Where |
| --- | --- | --- |
| 0.1 of the visible frame | Narrowest a zone gets when a divider moves | `Sources/KokoCore/Zones/ZoneGeometry+Divider.swift:11` |
| 1/4, 1/3, 1/2, 2/3, 3/4 | Magnet stops for a dropped divider | `Sources/KokoCore/Zones/ZoneGeometry+Divider.swift:14` |
| 0.02 of the visible frame | Magnet pull distance | `Sources/KokoCore/Drag/DragTuning.swift:21` |
| 0.001 | Tolerance for edges counting as on the same line | `Sources/KokoCore/Zones/ZoneGeometry+Divider.swift:45` |
| 2 pt | Size change that makes a drag a resize; edge change that counts as moved; size change that switches the grab | `Sources/KokoCore/Drag/DragTuning.swift:31` (`sizeTolerance`) |
| 4 pt | Origin change at the same size that makes a drag a move | `Sources/KokoCore/Drag/DragTuning.swift:31` (`moveThreshold`) |
| 6 pt | How far outside a window's edge a mouse-down may still resize it | `Sources/KokoCore/Drag/DragTuning.swift:22` (`resizeMargin`) |
| 1/30 s | How often ⇧ is read during a drag | `Sources/KokoPlatform/Pointer/PointerService.swift:27` |

## Divergences

- Issue 02 (resolved) says every shown member placed in a changed zone gets a restore; the code also skips left-alone windows (`WorkspaceState+Pointer.swift:137`). This is deliberate: Issue 02's comments record the left-alone case being added in its first review round, with the test `` ZoneResizeTests.`a left-alone window in a changed zone is not restored` ``.
- Otherwise none found. Issues 01 and 04 (resolved) match the code, and so do the glossary entries "Divider", "Free placement" and "Drag tracker" and the revised OQ-12.

## Open points

- A left-alone window in a changed zone keeps its zone placement but is not moved when the divider moves. When a minimized member of the active workspace comes back, koko moves nothing (`` LeftAloneComebackTests.`a minimized member of the active workspace observed restored stops being left alone, nothing moves` ``), so it probably reappears at its old zone frame, overlapping the new split until the next switch. Not traced end to end with a divider move; see [Windows come and go](windows-come-and-go.md).
- The grab switch for a resize from outside the edge (Issue 04) has never passed a check with real windows (Issue 03 check 7 failed with JankyBorders running). Whether it works on a Mac without a focus-border app is known from tests only.

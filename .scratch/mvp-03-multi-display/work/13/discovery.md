# Issue 13 discovery: snap, zone overlay and focus border on every display

Base: main at 796d5ec (Issue 12 merged). Same shape as `work/12` (core reads one layout); only what differs is listed.

## Files that change

- `Drag/WorkspaceState+Pointer.swift`: `mainDisplayZones()` (:176-184) becomes `zones(on: DisplayID)`. `highlight(at:replacing:)` (:233-255) reads `zones(on:)` of the display under the cursor, none on no display. `follow` (:215, :223) drops the `isSnappable` gate. `drop()` (:55-103): the snap check moves before the cross-display branch; a `.moving` drop without ⇧ whose highlight is in `zones(on: D)` for the cursor's display D crosses first when D is not the window's own (`cross`, `+Membership.swift:52`, at the zone frame), then writes `.zone(id, D)` into the workspace shown on D and emits one restore. `isSnappable` (:170-174) goes; `moveDividers` keeps its main-only guard inline (`windows[grab.window]?.display == main.id`) until Issue 16.
- `Drag/ZoneOverlayModel.swift:7-41`: `display: DisplayID?`; the cursor's display while a shown window moves without ⇧ (normal and build mode), else main in build mode, else nil. Zones from `zones(on:)`. `init(zones:highlighted:)` gains `display:`.
- `Drag/FocusBorderModel.swift:15-27`: the owner workspace of the focused member (`owner(of:)`), required to be in `desk.shown.values`; the zone check stays.
- `KokoPlatform/ZoneOverlay/ZoneOverlay.swift:121-128`: `nonisolated static func panelFrame(for: ZoneOverlayModel, displays: [Display]) -> CGRect?` (global, SW-41): the union of the zones clipped to the named display's frame; `rebuild` flips it. `:45` default model gains `display: nil`. FocusBorder.swift unchanged.
- `scripts/smoke/zones.py` loops over `kk.screens()`; new `scripts/smoke/inset.py`; `scripts/smoke.sh` usage (`sed -n '6,17p'`); `kk.py` gains `koko_state()` (runs the installed `koko state`) and `settings()`.
- `docs/spec/zones-drag-and-snap.md` (:3, :11, :27, :99, :107, :193, :200, :205, :207), `docs/spec/focus-border.md` (:31-45, :166, :170-172, :196).

## Tests (test first)

- New: `DropTests` / `CrossingDisplaysTests` SW-20 snap onto the AW (fixture A, workspace 1 → 2, restore top y = -1050), ⇧ and no-highlight cases free; hysteresis case on fixture A and a two-test-display touching-zones case (`DragTrackerTests`); `ZoneOverlayModelTests` cursor on AW / MacBook / build mode; `ZoneOverlayTests` (KokoPlatform) panel frame; `FocusBorderModelTests` AW zoned / free / hidden; `EnginePointerTests` two-display restore (OwnerDisplays).
- Replaced (named in Comments): `ZoneOverlayModelTests."no zones show before a drag moves, while it resizes, or with the cursor on another display"` (its `onTheSideDisplay` case), `ZoneOverlayModelTests."a drag of a window on the AW2724HF shows no zones over either display and its drop snaps nowhere"` (Issue 04), `MembersOnEveryDisplayTests."a free drop that stays on the AW2724HF…"` (holds ⇧), `CrossingDisplaysTests` drop and tall-window cases (Issue 06, hold ⇧), `DropTests` cross-display free drops (hold ⇧), `MainDisplayReadsTests` border case (Issue 09). Prior art: `CrossingDisplaysTests.dragAndDrop`, `DropTests.dragAndDrop`, `EnginePointerTests.snap`.
- Mechanical: every `ZoneOverlayModel(zones:highlighted:)` gains `display:`.

## Defaults taken

- A snap onto another display crosses whatever display holds the dropped frame's centre (the restore puts it inside D), so the tall-window rule applies to free drops only.
- Cursor on no display (a gap): no highlight; the overlay hides in the normal view and shows main in build mode.
- Panel frame clips the zone union to the display's `frame` (not visibleFrame); nil with no zones or an unknown display.
- `kk.koko_state()` calls `~/.local/bin/koko state`, falling back to the bundle's `Contents/MacOS/koko`.

## Risks

- Random-sequence guard counters may change (drops across displays now snap); checked when the suite runs.
- Overlay over the AW's Space and border spill at the y=0 seam need the owner's hand check; not run here.

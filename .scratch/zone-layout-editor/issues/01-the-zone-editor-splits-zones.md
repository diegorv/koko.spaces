# 01: The zone editor splits zones

**What to build:** the first slice of the zone layout editor ([spec](../spec.md), owner decisions 1–6, 12 and 15–18).

In build mode, the build panel gets an "Edit zones…" button. It opens an editor over the build display's `visibleFrame`, drawing the zones of the workspace shown there (active variant, current display configuration) with their numbers. A click splits the zone under the pointer top and bottom. A right-click or ⇧-click splits it left and right. Each split changes only the editor's draft, and no window moves. Done applies the draft in one event: the windows of changed zones move once, and settings.json is written once. Esc, or Cancel, discards the draft and leaves build mode on as before. While the editor is open, every global hotkey is off and the pointer service arms no drag. A change under the editor discards the draft with a HUD (owner decision 4).

Delete, divider drags and the zone content come in Issues 03, 04 and 05.

**Files:**
- Core: Sources/KokoCore/Zones/ZoneGeometry+Editing.swift (new), Sources/KokoCore/Zones/ZoneGeometry+Divider.swift (`minimumZoneFraction` made `package`), Sources/KokoCore/Zones/ZoneLayoutDraft.swift (new), Sources/KokoCore/Events/Event.swift, Sources/KokoCore/Workspace/WorkspaceState+Handle.swift, Sources/KokoCore/Workspace/WorkspaceState+ZoneEditor.swift (new), Sources/KokoCore/Drag/WorkspaceState+Pointer.swift, Sources/KokoCore/BuildMode/BuildModePanelModel.swift
- Platform: Sources/KokoPlatform/Engine/Engine.swift (or a new Engine+ZoneEditor.swift), Sources/KokoPlatform/Hotkeys/HotkeyService.swift, Sources/KokoPlatform/Pointer/PointerService.swift
- App: Sources/KokoSpaces/BuildModePanelView.swift, Sources/KokoSpaces/ZoneEditorPanelController.swift (new), Sources/KokoSpaces/ZoneEditorView.swift (new), AppDelegate.swift (wiring)
- Tests: Tests/KokoCoreTests/ZoneEditingGeometryTests.swift (new), Tests/KokoCoreTests/ApplyZoneLayoutTests.swift (new), Tests/KokoCoreTests/BuildModePanelModelTests.swift, Tests/KokoCoreTests/Support/RandomEvents.swift, Tests/KokoCoreTests/RandomSequenceTests.swift, Tests/KokoPlatformTests/EngineZoneEditorTests.swift (new), Tests/KokoPlatformTests/EngineHotkeyTests.swift, Tests/KokoPlatformTests/EngineVariantsTests.swift
- Docs and notices: THIRD_PARTY_NOTICES.md, docs/spec/build-mode-and-templates.md, GLOSSARY.md

**Blocked by:** daily-workflow-gaps 17, 18 and 19 (owner decision 16)

**Status:** needs-triage

**Notes:**

- Line numbers are from main at e4cd69e. Issues 17 to 19 run first and move some of them, so find the code by name.

What happens today:
- Two paths change a zone layout.
  - A template choice goes through `Arrangement.replaceZones` (`Sources/KokoCore/Workspace/Arrangement.swift:28-59`). It mints a new id for every zone and remaps placements and seats by overlap.
  - A window-edge resize goes through the private `moveDividers` (`Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:129-177`). It keeps ids by index (`Zone(id:rect:accordion:)` at `:159`) and restores the shown, not-left-alone members of changed zones in window-key order (`:162-177`).
- The panel's per-zone event `setAccordion` (`Sources/KokoCore/Workspace/WorkspaceState+Accordion.swift:122-130`) shows the guard pattern: `desk.view == .building`, `display == desk.buildDisplay`, and the workspace shown there.
- A zone's number is its index + 1. It is used by ⌃⌥⌘F-n (`WorkspaceState+Zone.swift`), by the overlay (`ZoneOverlayModel.swift`), and by settings.json seats and marks (`VariantSeat.swift`, `TemplateAccordion.swift`).
- Transient UI state lives on the Engine as "Not core state" properties (`Sources/KokoPlatform/Engine/Engine.swift:29-51`: `renaming`, `isNamingTemplate`, `isRecordingHotkey`…).
- `HotkeyService.wanted` unregisters every binding while `isRecordingHotkey`. It turns off the build-mode Esc while a name prompt is open (`Sources/KokoPlatform/Hotkeys/HotkeyService.swift:79-90`).
- Esc while building is `.setBuildMode(false)` (`Sources/KokoCore/Hotkeys/HotkeyBinding.swift:11-14`, pinned by `HotkeyBindingTests.swift:61-62`). That stays as it is outside the editor.
- The mouse tap is listen-only. A press over the editor would still arm a drag on the app window under it, because `windowUnderCursor` skips non-zero window layers (`WorkspaceState+Pointer.swift:13-19`, `PointerService.swift:172-225`). If Done then moves that window before the mouse-up is handled, the grab turns into a drop.
- Zone fractions are of `Display.visibleFrame`, with the menu bar, the Dock and the bar inset already taken off (`Sources/KokoCore/Displays/Display.swift:5-13`). Plonk draws over `NSScreen.visibleFrame`, so do not copy that.
- After every event, the Engine writes state.json and mirrors the variants into settings.json (`Engine.swift:283`, `Engine+Variants.swift:11-17`).

The change:
- **Geometry** (`ZoneGeometry+Editing.swift`), ported from Plonk `references/Plonk/App/Sources/plonk/Zones.swift`: `split` (`:211-232`), `snapValue` and `grid` (`:33`, `:61-65`). The file gets the header `// Copied in part from Plonk (MIT, Copyright (c) 2026 ostapondo), App/Sources/plonk/Zones.swift (split, snapValue, grid).` (SW-44, as `ZoneGeometry+Divider.swift:1` does), and THIRD_PARTY_NOTICES lists it.
  - Rename into koko vocabulary: `splitting(_ zones: [ZoneRect], at index: Int, at fraction: Double, _ direction: SplitDirection) -> [ZoneRect]?`, with `SplitDirection` being `.topAndBottom` or `.leftAndRight`.
  - Use `minimumZoneFraction` (0.1, made `package`), not a second constant.
  - The kept half stays at `index`, and the new half is appended. Untouched rects are returned unchanged.
- **Draft** (`ZoneLayoutDraft.swift`, KokoCore, `Equatable`, `Sendable`): the target (`display: DisplayID`, `workspace: WorkspaceID`, `variant: Int`, `configuration`, matching the types `WorkspaceState` uses) and `zones: [DraftZone]`. `DraftZone` is `id: ZoneID?` (nil for a new zone) and `rect: ZoneRect`.
  - `ZoneLayoutDraft.opening(_ state: WorkspaceState, on display: DisplayID) -> ZoneLayoutDraft?` builds it from the build display's arrangement. It is nil outside build mode or with no layout.
  - `splitting(at point:, _ direction:) -> ZoneLayoutDraft?` finds the smallest zone containing the point (Plonk `zoneIndex`, `ZoneCanvas.swift:177-187`) and splits it there.
  - `isStale(in state:) -> Bool` is true when build mode is off, the build display changed, the shown workspace, its active variant or the current configuration changed, or the zone ids it started from are no longer the layout's. The last case means the layout changed under it.
- **Event** `.applyZoneLayout(ZoneLayoutDraft)` in `Event.swift`, dispatched in `WorkspaceState+Handle.swift` to the rule in `WorkspaceState+ZoneEditor.swift`:
  - The guards: the draft is not stale. Every rect is in bounds (0…1 with the codec's tolerance), at least `minimumZoneFraction` on each side, and `ZoneGeometry.overlaps` is empty. In this Issue, every original id is still present, because removing one is Issue 03. Anything else returns `[]` and changes nothing.
  - New zones get `nextIDs.mintZoneID()` in draft order, `accordion: nil`. Kept zones keep their id and accordion. Store `ZoneLayout(zones:)` in the draft's arrangement. Placements and seats do not change.
  - Effects: extract the tail of `moveDividers` (`WorkspaceState+Pointer.swift:158-177`) into one internal helper. It takes the workspace, the configuration, the new zones, the changed ids and the display, and returns the restores in window-key order. Both rules call it. Store the layout first, so accordion counts come from it (`WorkspaceState+Accordion.swift:85-98` skips windows the event restored).
- **Engine** (platform): `zoneEditor: ZoneLayoutDraft?`, documented as "Not core state, like `renaming`."
  - `openZoneEditor()` sets it from `ZoneLayoutDraft.opening`.
  - `editZoneDraft(_:)` replaces it, from the view.
  - `finishZoneEditor()` sends `.applyZoneLayout` and clears it. `cancelZoneEditor()` clears it.
  - After every processed event, if `zoneEditor?.isStale(in: state) == true`, clear it and run `.announce("Zone edit discarded: displays changed")`. Use "Zone edit discarded" when build mode ended for another reason.
- **Hotkeys:** `HotkeyService.wanted` treats an open editor like `isRecordingHotkey`. Every binding is unregistered and the build-mode bindings are off, so the editor's own key handling receives Esc and Return.
- **Pointer:** while the editor is open, `PointerService` arms no grab. A press neither starts a drag nor changes the tracked desktop click.
- **UI** (`Sources/KokoSpaces`):
  - `ZoneEditorPanelController`: a borderless, non-activating `NSPanel` subclass with `canBecomeKey` true (SW-17, like the name prompt), one per open editor. Its frame is the build display's `visibleFrame` converted at the boundary (SW-41). Its level is above the zone overlay and the build panel, its collection behaviour matches `BuildModePanelController`'s, and it keeps `FocusBorderPanel`'s no-clamp override for the display above main. It hosts `ZoneEditorView` through `NSHostingView`.
  - `ZoneEditorView` (SwiftUI) draws each draft zone tinted with `ZoneOverlayAppearance.palette`, with its number. A press that moves under 4 pt splits on release (Plonk `ZoneCanvas.swift:111-117`). ⇧ is read at press and at release. A right-click splits left and right: check first whether SwiftUI on macOS 26 reports it, and port `RightClickCatcher.swift` (with its header) only if not.
  - A bottom card shows "Click: split top and bottom · Right-click or ⇧-click: split left and right" and the buttons Done (Return) and Cancel (Esc).
  - The build panel's "Edit zones…" button is enabled when `BuildModePanelModel` says the build display's workspace has a zone layout.
- **Out of scope:** delete, divider drags, seat and accordion drawing, keyboard editing, other displays.

**Rules:** SW-8, SW-13, SW-14, SW-15, SW-17, SW-18, SW-20, SW-22, SW-23, SW-24, SW-26, SW-29, SW-41, SW-42, SW-43, SW-44, SW-47.

- [ ] Test first (SW-20): `ZoneEditingGeometryTests`.
  - Plonk's split tests, ported and renamed (`ZoneGeometryTests.swift:51-73`): a vertical split snaps and keeps the area, a horizontal split, a split too close to an edge is refused, an index out of range is refused.
  - A table over the built-ins (`BuiltInTemplates.swift`):
    - Full top and bottom at 0.5 gives (0,0,1,0.5) and (0,0.5,1,0.5).
    - Full left and right at 0.5 gives exactly Halves' rects.
    - Halves zone 1 left and right at 0.75 gives (0.5,0,0.25,1) at index 1 and (0.75,0,0.25,1) appended.
    - A cut at 0.52 lands on 0.5.
    - A zone 0.19 wide is refused left and right, and one 0.2 wide is accepted.
    - For every row, the area is kept, every rect is in bounds, nothing overlaps and untouched rects are equal.
- [ ] Test first: after a split, `ZoneGeometry.movingDivider` on the new line moves both halves as one run.
- [ ] Test first: `ZoneLayoutDraft`. `opening` mirrors the build display's layout with its ids. `splitting(at:)` hits the smallest zone under the point. `isStale` is true after each change in owner decision 4 (one argument per case) and false after an unrelated event (a window opening on another display).
- [ ] Test first: `ApplyZoneLayoutTests`, "splitting zone 1 of Halves top and bottom keeps its id, windows, seat and accordion on the top half and adds one empty zone last".
  - Setup: two windows in zone 1, with the app seated there.
  - The layout has three zones, and zone 1 keeps its id with the top half.
  - The new zone has one new id (`nextIDs` advances by one), is last and is unmarked.
  - Placements and seats are unchanged.
  - The effects are exactly the two `.restore`s to the top half's frame, in window-key order.
  - The invariants hold after the step.
- [ ] Test first: a vertical accordion zone holding two windows, split top and bottom. The mark and both windows stay on the top half, restored at `accordionFrame` with count 2. The new zone is unmarked.
- [ ] Test first: a draft that is stale, has a rect out of bounds, under 0.1 or overlapping, or misses an original id changes nothing and returns `[]` (one argument per case).
- [ ] Test first: scope. After Done, the workspace's other variant keeps its layout when chosen again. Another workspace with the same template keeps its layout. On `TwoDisplayDesk`, the other configuration's arrangement is unchanged.
- [ ] Test first: numbers. After splitting zone 1 of Thirds, the new zone is zone 4. `variantDefinitions` writes it, and `adoptVariantDefinitions(variantDefinitions, savedIn: currentConfiguration)` then changes nothing (no id re-minted).
- [ ] Test first: `RandomEvents` gets an `applyZoneLayout` branch on its own stream, which splits a random zone of the build display's draft. `RandomSequenceTests` counts applied splits, the count is > 0 for every seed, and the invariants hold after every step. The counters added by Issues 17 to 19 stay > 0.
- [ ] Test first: `EngineZoneEditorTests`.
  - Opening sets `zoneEditor`, and no state or file changes.
  - Cancel clears it, with no event and no write.
  - Done sends one `.applyZoneLayout` and writes settings.json once (like `EngineVariantsTests.swift:142`).
  - A display change that keeps build mode on clears it and announces "Zone edit discarded: displays changed".
  - A window opening elsewhere keeps it.
- [ ] Test first: `EngineHotkeyTests`. With the editor open, no binding is registered and the build-mode bindings are off. After Cancel, both come back as before.
- [ ] Test first, if `PointerService` has a test seam (`EnginePointerTests`): a press and release with the editor open arms no grab. If it has no seam, the manual check below covers it, and the review records that.
- [ ] Guard, passing before and after: `ZoneResizeTests`, `ZoneDividerTests`, `BuildModeTests` and `HotkeyBindingTests` unchanged.
- [ ] Docs, as built:
  - `docs/spec/build-mode-and-templates.md` gets an editor section, and `:201` "Not covered" keeps only delete and dividers.
  - GLOSSARY "Zone layout editor" points at this folder instead of MVP 04.
  - New entries: "Zone draft" (the editor's unapplied layout) and "Split".
  - "Build-mode panel" lists "Edit zones…".
- [ ] Manual check after install, on the owner's Mac, filled in by Issue 02.
- [ ] The typecheck check and the full suite pass.

## Comments

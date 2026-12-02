# 05: The zone editor shows what each zone holds

**Status:** needs-triage
**Blocked by:** 03

**What to build:** zone content in the zone editor ([spec](../spec.md), owner decision 14). Each zone of the draft shows its number, its accordion mark (↔ or ↕), and the icon and name of each app seated there, as Done will leave them. A newly split zone starts empty. When a neighbour grows to fill a deleted zone, it inherits that zone's seats. When the deletion leaves a hole, the deleted zone's apps disappear from the preview. The content is read-only.

The current build panel and overlay omit the seat list. Seats were the main content of the owner's previous editor. [Build mode scope](../../../docs/spec/build-mode-and-templates.md#not-covered) · [Previous editor](../../archived/aeroespace-fork/work/ui.json)

**Files:** Sources/KokoCore/Zones/ZoneLayoutDraft.swift (or a new ZoneEditorModel.swift in KokoCore), Sources/KokoSpaces/ZoneEditorView.swift, Tests/KokoCoreTests/ZoneEditorModelTests.swift (new), docs/spec/build-mode-and-templates.md, GLOSSARY.md

**Notes:**

The arrangement stores an ordered list of app bundle IDs for each zone ID. The overlay labels a zone with its number and appends ↔ or ↕ when marked. [Arrangement](../../../Sources/KokoCore/Workspace/Arrangement.swift) · [VariantSeat](../../../Sources/KokoCore/Settings/VariantSeat.swift) · [ZoneOverlayModel](../../../Sources/KokoCore/Drag/ZoneOverlayModel.swift)

[Issue 03](03-the-zone-editor-deletes-zones.md) will provide the pure KokoCore function that the reducer calls on Done.

### Proposed change

- **A pure model** in KokoCore (`ZoneEditorModel`, built from `WorkspaceState` and `ZoneLayoutDraft`) gives one row per draft zone: its number, its accordion direction (nil for new zones) and its seated bundle ids in seat order. Seats come from the draft's arrangement and pass through Issue 03's deleted-zone rule, the same function the reducer uses, so the preview cannot drift from Done.
- **UI:** each zone draws its number and mark as the overlay does. Under them it draws up to four rows of app icon and name, resolved from the bundle id at the platform boundary (NSWorkspace), then "+N more". A zone too small for the rows shows the count only.
- **Out of scope:** windows that are not seated, editing seats, an app picker.

**Rules:** SW-13, SW-14, SW-20, SW-29.

- [ ] Test first: `ZoneEditorModelTests`, a table (SW-20).
  - Opening on Halves with apps seated in each zone gives two rows with their apps.
  - After a split, the new zone has no apps and no mark, and the kept half keeps its own.
  - After deleting a seated zone with a receiver, the receiver lists its own apps then the moved ones, without duplicates.
  - After a delete that leaves a hole, those apps are gone.
  - The rows match what `applyZoneLayout` then stores (same state, compare seats).
- [ ] After implementation, update the docs so `docs/spec/build-mode-and-templates.md`'s editor section says what a zone shows, and the [Seat glossary entry](../../../GLOSSARY.md) mentions the editor. Update the build mode scope to describe where seats are shown.
- [ ] The typecheck and the full test suite pass.
- [ ] After merge, record the live run's report path, verdict and scenario results in Comments per the [tracker sign-off instructions](../../../docs/agents/issue-tracker.md#e2e-sign-off-for-issues-that-touch-the-desk). `day-04` checks the horizontal mark and seats of the Notes stack. `presets-01` checks seat order after reseating VS Code in a vertical stack. Both exercise the existing build panel. The editor preview still needs the [editor check](#editor-check).

E2E: day-04, presets-01

### Editor check

- [ ] After installing the editor, open a layout with seated apps and marked zones. Check each zone's number, mark, app icons and names against its seats in order. With five apps, check that the editor shows four rows and “+1 more”. A tiny zone shows only the app count beneath its label.
- [ ] Compare each preview with the seats after Done. Split a seated zone, delete a seated zone whose neighbour grows, then try a deletion that leaves a hole. Record the observed previews and outcomes in Comments using the [manual check rules](../../../docs/manual-checks.md#rules-for-every-check).

## Comments

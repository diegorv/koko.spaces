# 05: The zone editor shows what each zone holds

**What to build:** zone content in the zone editor ([spec](../spec.md), owner decision 14). Each zone of the draft shows its number, its accordion mark (↔ or ↕), and the icon and name of each app seated there, as Done will leave them. That includes the seats a deleted zone hands to the zone that grew (Issue 03), and none on a zone that is new or that received a hole. The content is read-only: seats are not edited here.

Seats are shown nowhere in koko today (`docs/spec/build-mode-and-templates.md:204`). They were the main content of the owner's previous editor (`.scratch/aeroespace-fork/work/ui.json`).

**Files:** Sources/KokoCore/Zones/ZoneLayoutDraft.swift (or a new ZoneEditorModel.swift in KokoCore), Sources/KokoSpaces/ZoneEditorView.swift, Tests/KokoCoreTests/ZoneEditorModelTests.swift (new), docs/spec/build-mode-and-templates.md, GLOSSARY.md

**Blocked by:** 03

**Status:** needs-triage

**Notes:**

What happens today (find the code by name):
- Seats are keyed by zone id in the arrangement (`Arrangement.swift`, `seats`), and by bundle id per app (`VariantSeat.swift`).
- The overlay draws "N ↔" and "N ↕" (`ZoneOverlayModel.swift:52-58`).
- Issue 03's deleted-zone rule is a pure KokoCore function that the reducer calls on Done.

The change:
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
- [ ] Docs, as built: `docs/spec/build-mode-and-templates.md`'s editor section says what a zone shows, and `:204` says the editor shows seats. GLOSSARY "Seat" mentions it.
- [ ] Manual check after install, in Comments.
  - Seated apps appear in the right zones with icons.
  - A split, a delete with a receiver and a delete leaving a hole preview what Done then does.
  - A tiny zone shows a count.
- [ ] The typecheck check and the full suite pass.

## Comments

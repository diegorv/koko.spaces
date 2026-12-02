# 03: The zone editor deletes zones

**What to build:** delete in the zone editor ([spec](../spec.md), owner decisions 7 to 10). Each zone of the draft shows a ✕ when the draft has two zones or more.

Deleting a zone grows a neighbour that cleanly fills its space, or a whole row or column of neighbours. When none does, the space stays a hole. Ties go to the neighbours on the left first, then right, top, bottom (Plonk's order). The remaining zones are renumbered.

On Done, a deleted zone's windows and seats behave by the rules below:
- When zones grew, they go to the grown zone that overlaps the deleted zone most (first in layout order on a tie). Seats are appended without duplicates.
- When the delete left a hole, its windows become free placements at their current frame and its seats are dropped.
- Its accordion mark is dropped either way.

The layout is no longer always a tiling (ADR-0012).

**Files:** Sources/KokoCore/Zones/ZoneGeometry+Editing.swift, Sources/KokoCore/Zones/ZoneLayoutDraft.swift, Sources/KokoCore/Zones/ZoneLayout.swift, Sources/KokoCore/Workspace/WorkspaceState+ZoneEditor.swift, Sources/KokoCore/Workspace/Arrangement.swift, Sources/KokoCore/Workspace/Invariant.swift, Sources/KokoCore/Workspace/WorkspaceState+Invariants.swift, Sources/KokoSpaces/ZoneEditorView.swift, Tests/KokoCoreTests/ZoneEditingGeometryTests.swift, Tests/KokoCoreTests/ApplyZoneLayoutTests.swift, Tests/KokoCoreTests/ZoneLayoutTests.swift, Tests/KokoCoreTests/Support/RandomEvents.swift, Tests/KokoCoreTests/RandomSequenceTests.swift, THIRD_PARTY_NOTICES.md, docs/spec/build-mode-and-templates.md, docs/spec/zones-drag-and-snap.md, GLOSSARY.md

**Blocked by:** 01, 02

**Status:** needs-triage

**Notes:**

What happens today (find the code by name; lines are from main at e4cd69e):
- Nothing deletes one zone. Only `Arrangement.replaceZones` drops zones, and it replaces the whole layout (`Arrangement.swift:28-59`).
- `ZoneLayout.zone(overlappingMost:)` returns the first zone when no zone overlaps the rect at all (`ZoneLayout.swift:26-33`). `best` starts nil, so an overlap of 0 wins. Over a hole, its callers (`replaceZones`, the variant change's mapping in `WorkspaceState+Variants.swift`) would send a window and its seat to zone 1. A hand-edited settings.json can already reach this.
- Invariant 12 requires each seat key to be a zone of the layout (`Invariant.swift:37`, `WorkspaceState+Invariants.swift:153-169`). No invariant checks that a `.zone` placement names a zone of its layout. `frame(of:)` returns nil for one that does not, so the window is silently never restored (`WorkspaceState+Switch.swift:256-262`).
- The variant fallback for a window with no zone is a free placement at its shown frame, else its last shown frame (`WorkspaceState+Variants.swift:62-68`).
- GLOSSARY and the specs state the tiling as a rule: `GLOSSARY.md:88` "the layout stays a tiling" and `docs/spec/build-mode-and-templates.md:81` "no gap between zones". The template test "every template tiles the whole display" stays true for the built-ins.

The change:
- **Geometry:** port Plonk's `removeAndHeal` (`references/Plonk/App/Sources/plonk/Zones.swift:263-298`) into `ZoneGeometry+Editing.swift`, and add it to the file header. Rename it `removingAndHealing(_:at:) -> (zones: [ZoneRect], grown: [Int])`, so the indices of the zones that grew (in the result's order) come back with the rects. Keep Plonk's direction order.
- **Draft:** `ZoneLayoutDraft.deleting(at index:) -> ZoneLayoutDraft?` is nil when the draft has one zone. It keeps each grown zone's id.
- **The deleted-zone rule** is one pure function in KokoCore that both the reducer and Issue 05's preview call. For each original id missing from the draft, its receiver is the kept zone whose new rect overlaps the deleted zone's old rect most, if any overlaps by more than the codec's tolerance; a tie goes to the first in layout order. With no receiver, the zone left a hole.
- **Reducer** `applyZoneLayout`: lift Issue 01's "every original id present" guard.
  - For each removed id with a receiver, its `.zone` placements move to the receiver, and its seats are appended to the receiver's without duplicates.
  - With no receiver (a hole), its members get a free placement at their shown frame (else their last shown frame, as the variant fallback does), and its seats are removed.
  - The removed zone's accordion mark goes with it.
  - The restores cover the changed zones, the receivers and the moved members. A member that became free does not move.
- **`zone(overlappingMost:)` returns nil when no zone overlaps by more than the tie tolerance.**
  - `replaceZones`: a member with no zone gets a free placement at its shown frame, and its seat is dropped.
  - The variant mapping falls back the way it already does for a nil layout.
  - Built-in templates tile, so no template test changes. Add a test with a layout that has a hole.
- **Two new invariants** in `Invariant.swift` and the checker: every `.zone` placement names a zone of its arrangement's layout, and zone ids are unique within a layout. If an existing test or random sequence breaks on them, stop and report the path. Do not weaken them.
- **UI:** each zone shows a ✕ in its top-right corner when the draft has two zones or more (Plonk `ZoneCanvas+Drawing.swift:12, 34-36`). A press on ✕ deletes and does not split.
- **Out of scope:** dividers, the content preview, refusing a delete.

**Rules:** SW-13, SW-20, SW-23, SW-29, SW-42, SW-44, SW-47.

- [ ] Test first: Plonk's heal tests, ported and renamed (`ZoneGeometryTests.swift:74-122`, including "healed result never overlaps"). Then a table over the built-ins, one row per case:
  - Halves: delete zone 0, and zone 1 becomes Full.
  - Thirds: delete the middle zone, and the left zone grows (tie broken by order).
  - Quarters: delete the top-left zone, and the top-right zone grows (Plonk's order).
  - Priority: delete the large left zone, and both right zones grow; delete the top-right zone, and the bottom-right zone grows.
  - A pinwheel layout with no clean neighbour leaves a hole, and `grown` is empty.
  - For every row: in bounds, no overlap, and the grown indices are right.
- [ ] Test first: `ApplyZoneLayoutTests`, one test per rule.
  - Delete with one receiver: the windows and seat move to it, and the restores are in key order.
  - Delete with a whole row growing: the receiver is the zone overlapping most.
  - Delete leaving a hole: the members become free at their frame with no restore, the seats are gone, and the remaining zones are renumbered.
  - Delete of an accordion zone: the mark is gone, and the receiver keeps its own.
  - The invariants hold after every step, the new ones included.
- [ ] Test first: `ZoneLayoutTests`. `zone(overlappingMost:)` of a rect over a hole is nil, and ties still pick the first (Issue 11's test unchanged). A template applied over a layout whose zone a window sits in a hole of: the window becomes free, its seat dropped.
- [ ] Test first: the draft cannot delete its last zone.
- [ ] Test first: `RandomEvents`' `applyZoneLayout` branch also deletes (it never deletes the last zone). `RandomSequenceTests` counts deletes and holes, both > 0 for every seed, with the invariants after every step.
- [ ] Docs, as built:
  - `GLOSSARY.md:88` "Divider" loses "the layout stays a tiling" for layouts the editor drew.
  - New entries "Heal" and "Hole", kept apart from the spacing "gap" of `docs/spec/zones-drag-and-snap.md`.
  - `docs/spec/build-mode-and-templates.md`: `:81` says built-in templates tile and an edited layout may have holes, and the editor section gains delete.
- [ ] Once delete is implemented, add a runnable desk scenario that clicks ✕ and Done in Halves, Thirds, Quarters, Priority and a layout that leaves a hole. Check the window frames after Done against the receiver or hole rule above. Check the remaining overlay numbers, send a window to a renumbered zone with ⌃⌥⌘F-n, and relaunch to verify that the edited layout persists. Include the scenario in this Issue’s E2E selection when it is runnable.
- [ ] For the physical function-key check, follow [manual check 4 on the MacBook keyboard](../../../docs/manual-checks.md#4-fnf1-on-the-macbooks-own-keyboard) and record whether koko receives ⌃⌥⌘F1 with or without fn in the stock Halves layout.
- [ ] Run the existing divider-resize and window-placement regressions. Record the report path, verdict and scenario results in Comments following the [E2E sign-off instructions](../../../docs/agents/issue-tracker.md#e2e-sign-off-for-issues-that-touch-the-desk).
- [ ] The typecheck check and the full suite pass.

E2E: zones-01, zones-02

## Comments

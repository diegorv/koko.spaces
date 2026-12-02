# 04: The zone editor drags dividers

**What to build:** divider drags in the zone editor ([spec](../spec.md), owner decisions 11 to 13).

A press within 12 pt of an inner zone edge grabs its divider. The display's border is not a divider. Dragging moves every zone edge on that divider together, through koko's `ZoneGeometry.movingDivider`, in the draft only. The divider snaps to 1/4, 1/3, 1/2, 2/3, 3/4 and to the edges of the other zones within 12 pt. A label on each side shows "51.6% · 780 pt" while dragging. A divider next to a hole stops at the next zone's edge. A drag that would still overlap is ignored, so the last valid draft stays. Done applies the drags with the rest of the draft.

Window-edge resize keeps its 0.02 magnet and its tests. It gains only the fix that stops a zone at the next zone across a hole.

**Files:** Sources/KokoCore/Zones/ZoneGeometry+Divider.swift, Sources/KokoCore/Zones/ZoneLayoutDraft.swift, Sources/KokoCore/Drag/WorkspaceState+Pointer.swift (call site only), Sources/KokoSpaces/ZoneEditorView.swift, Tests/KokoCoreTests/ZoneDividerTests.swift, Tests/KokoCoreTests/ZoneEditingGeometryTests.swift, Tests/KokoCoreTests/ZoneResizeTests.swift, THIRD_PARTY_NOTICES.md, docs/spec/build-mode-and-templates.md, docs/spec/zone-resize.md, GLOSSARY.md

**Blocked by:** 03

**Status:** needs-triage

**Notes:**

What happens today (find the code by name; line numbers were current on main on 2026-12-02):
- `movingDivider(_:at:edge:to:)` (`ZoneGeometry+Divider.swift:40`) always calls `magnet(position, tolerance: DragTuning.standard.magnetDistance)` (`:89`), at 0.02 of the frame, to the five `magnetStops` (`:14`). It has no edges input. Its only caller is window-edge resize (`WorkspaceState+Pointer.swift:170`).
- Its clamp uses the run's zones only. An edge with zones on one side defaults to 0 or 1 (`:84-89`), so over a hole a zone can grow into a zone outside the run, and nothing checks for overlap (`:91-102`, result stored at `WorkspaceState+Pointer.swift:177-179`).
- The pinned values: `ZoneDividerTests.swift:48-57` (0.49 snaps to 0.5, 0.34 snaps to 1/3, 0.42 stays 0.42) and `:100-101` (0.02), `ZoneResizeTests.swift:217` (49 %). The owner checked them by hand (`docs/spec/zone-resize.md:28-32`).
- Plonk's editor: a 12-pt grab band and the border excluded (`references/Plonk/App/Sources/plonk/ZoneCanvas.swift:196-222`), a live magnet to the stops plus the edges of zones not being moved, 12 pt per axis (`:40`, `:128-164`; `Zones.swift:88-96`), and an overlapping drag dropped through `lastValid` (`:95-101`).

The change:
- **`movingDivider` gains `snapping: DividerSnap`**, a value holding the stops, the extra edges and the per-axis tolerance. A `.windowResize` default keeps today's five stops at 0.02 with no edges, so the resize call site and its tests do not change. Port the edge part of Plonk's `magnet` (`Zones.swift:88-96`) with its header line, and keep koko's five stops (owner decision 12; Plonk's 11 would break `ZoneDividerTests` 0.42).
- **Across a hole, the clamp also stops at the nearest edge of any zone outside the run** that the moved zones would grow into, on the moved axis. This applies to both callers. Window-edge resize over a built-in template is unchanged, because templates have no holes.
- **Draft:** `ZoneLayoutDraft.movingDivider(at index:, edge:, to position:, tolerance:) -> ZoneLayoutDraft?`.
  - The snap edges are those of the zones not in the run (Plonk `edges(on:excluding:)`).
  - The tolerance is 12 pt converted per axis by the caller from the build display's `visibleFrame`.
  - The result is nil if `ZoneGeometry.overlaps` is not empty.
- **UI:**
  - A press within 12 pt of an inner edge grabs it. A press elsewhere is a split on release, as in Issue 01.
  - While dragging, the view shows the draft from `movingDivider`, or the last valid one.
  - Each side shows a label with the zone's share of the visible frame on that axis (one decimal, %) and its size in points.
  - Releasing the mouse keeps the draft. Nothing is sent until Done.
- **Out of scope:** a typed percentage field, a cross junction (Quarters) dragging as one grid line, keyboard steps.

**Rules:** SW-20, SW-23, SW-29, SW-44.

- [ ] Test first: `ZoneDividerTests`.
  - Every existing row passes unchanged with the default snap.
  - New rows with the editor's snap: 0.517 on a 1470 pt Halves stays 0.517 (about 25 pt from 0.5). 0.505 snaps to 0.5. An edge within 12 pt of another zone's edge snaps to it. Neither 0.4 nor 0.2 is a stop.
- [ ] Test first: the hole clamp. A layout with a hole beside zone A: dragging A's edge across the hole stops at the next zone's edge, through both the default and the editor snap, with no overlap. The same layout through `ZoneResizeTests`' window-edge resize stops there too.
- [ ] Test first: `ZoneLayoutDraft.movingDivider` keeps ids, refuses an overlap with nil, and leaves the display border alone.
- [ ] Guard: `ZoneResizeTests.swift:217` (49 %) and the rest of `ZoneResizeTests` pass unchanged.
- [ ] Docs, as built:
  - `docs/spec/build-mode-and-templates.md`: the editor section gains dividers, and "Not covered" loses them.
  - `docs/spec/zone-resize.md`: the hole clamp.
  - GLOSSARY "Divider" adds "or by dragging it in the zone layout editor", and "Magnet" is added.
- [ ] After merge, record the live regression report in Comments using the [tracker sign-off instructions](../../../docs/agents/issue-tracker.md#e2e-sign-off-for-issues-that-touch-the-desk). `day-01` checks the 49 % window-edge drop back to half. `zones-01` checks window-edge drags on Halves, including the half and third magnets and the minimum-width clamp.
- [ ] Once the editor ships, check these editor gestures on the MacBook and the AW2724HF. The scenarios above use a window edge. Follow the [manual check setup](../../../docs/manual-checks.md#rules-for-every-check) and record the build and observations for each display in Comments.
  - Grab the divider between two empty zones within 12 pt. The display border cannot be dragged.
  - Drag near each quarter, third and half stop and near another zone's edge. Check that the draft snaps within the 12 pt band and follows the pointer outside it.
  - Check the percentage and point labels on both sides against the display's visible frame.
  - Drag across a hole. The divider stops at the next zone's edge.
  - Release the divider. The draft keeps the new split and the windows stay in place until Done applies it.
- [ ] The typecheck check and the full suite pass.

E2E: day-01, zones-01

## Comments

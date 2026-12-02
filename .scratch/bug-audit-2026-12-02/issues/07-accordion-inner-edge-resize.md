# 07: Resizing an accordion window by its inner edge moves the divider where it was dropped

**What to build:** Dragging the inner edge of a window in an accordion zone moves the zone divider by the drag's distance, so the window ends where the edge was dropped, whatever its accordion offset.

**Blocked by:** None (can start immediately).

Status: needs-triage
Source: bug audit 2026-12-02 (zones area; a second reading confirmed it)

## Problem and evidence

`Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:156-166` takes the new divider position from the dropped window's frame (`dropped.x`, `dropped.x + dropped.w`), `:170` moves the zone divider there, and `:187` restores through `zoneFrame`, which applies the accordion offset again. In an accordion, window `i` starts `i·step` after the zone's left edge and ends `(count−1−i)·step` before its right edge (`Sources/KokoCore/Zones/ZoneGeometry+Accordion.swift:16-23`). The only accordion resize test (`Tests/KokoCoreTests/ZoneResizeTests.swift:451-459`) uses a vertical accordion with a vertical divider, so the offset axis never meets the moved edge. `docs/spec/zone-resize.md` justifies putting the divider at the dropped edge only for a window about 4 pt off its zone.

Trigger: halves on a 1470 pt display, the left zone a horizontal accordion with A (front, `[0, 705]`) and B (`[30, 735]`), padding 30. Drag A's right edge 15 pt left, to 690: the divider jumps 45 pt (735 → 690), A ends at 660, and the right window grows 45 pt. Drag the edge to 900 instead: A lands at 870, 30 pt short of the drop.

## Acceptance criteria

- [ ] In an accordion zone, the divider moves by the drag delta from the zone's edge (`zoneEdge + (endEdge − startEdge)`), for the front window and for a back one.
- [ ] After the drop, the dragged window's moved edge is where it was dropped, within the existing tolerance.
- [ ] A window outside an accordion resizes as today.
- [ ] `ZoneResizeTests` add horizontal-accordion cases, front and back window.
- [ ] `zone-resize.md` states the accordion rule.

## Comments

- 2026-12-02: Found by a static audit at `de420a07`; the numbers above are worked from the code, not measured. No `E2E:` line yet: triage picks the scenarios.

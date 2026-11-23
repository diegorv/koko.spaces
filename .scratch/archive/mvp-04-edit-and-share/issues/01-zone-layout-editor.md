# 01: Zone layout editor

**What to build:** from build mode, the user opens a full-screen editor that draws the workspace's current zone layout over one display.

- A click splits a zone top and bottom. A right-click, or ⇧-click, splits it left and right.
- Divider drags stick to halves, thirds, quarters and neighbouring edges. The divider move itself exists already: `.scratch/zone-resize/` Issue 01 adds it to `ZoneGeometry` (a run of overlapping edges, a magnet, a minimum side), for resizing a zoned window by a shared edge; the editor reuses it and adds the snap to neighbouring edges.
- Deleting a zone makes its neighbour grow to fill the gap.
- Each edit applies at once to this workspace on this display only, and is saved like any other change (UX-1). Esc reverts to the zone layout the editor opened with, and Done closes the editor.
- Zones keep stable ids, so windows already in zones keep their zone through edits.

It is a trimmed port of Plonk's editor: zone names, per-layout gaps and keyboard editing are dropped. The resize math moves into the pure zone geometry, with Plonk's zone layout editing tests (split, adjust, remove and heal) ported alongside.

**Blocked by:** none
**Also needs (other feature):** mvp-01-one-display #16 (build mode), and the release gates of MVP 01 to 03 passed

**Status:** needs-triage

- [ ] Geometry tests for split, divider drag with magnet, and delete-and-heal, written against the pure functions moved out of the view.
- [ ] A reducer test: each edit applies to the workspace's zone layout at once, keeps the zone ids of untouched zones, and moves members of a deleted zone to the zone that grew.
- [ ] A reducer test: Esc after several edits restores the zone layout and placements the editor opened with; Done keeps the edits and closes the editor.
- [ ] The typecheck check and the full suite pass.

## Comments

- 2026-11-23: superseded by `.scratch/zone-layout-editor/` (spec and Issues 01-05), written from two multi-agent reviews of this Issue and the owner's answers. This file stays as reference.

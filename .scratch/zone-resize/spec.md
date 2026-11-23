# Resizing a zoned window moves its divider

Status: ready-for-agent

Zones are fixed today: resizing a window in a zone by its edges takes it out of the zone as a free placement, and its neighbour stays where it was (mvp-01-one-display spec, `pointer` drop row; OQ-12). The owner wants the opposite for the edge two zones share: on a 50/50 split, dragging the middle edge of one window to 60 % makes the split 60/40, and the other window follows. Owner's answers, 2026-11-19: the divider moves, with a magnet to halves, thirds and quarters; an outer edge and a resize with ⇧ keep today's free placement; this runs right after the bar bridge, ahead of MVP 02's triage.

## Problem Statement

Changing the split of a workspace means opening build mode and choosing another template, and only the built-in proportions exist (Halves, Thirds, 60/40, 40/60, Quarters, Priority). A resize by the shared edge, the gesture every user tries first, instead unsnaps one window and leaves a gap or an overlap with its neighbour.

## Solution

When a resize of a window placed in a zone ends, each edge that moved and that lies inside the zone layout (not on the visible frame's border) moves its divider to where the edge was dropped, snapped by a magnet when it is near a half, third or quarter. A divider is the run of zone edges on one line that overlap end to end, so every zone on either side of it changes together and the layout stays a tiling. The workspace's zone layout on that display changes, the window stays in its zone, and every shown window placed in a changed zone is restored to its new zone frame. An outer edge, or any resize with ⇧ held, keeps today's rule: a free placement at the dropped frame.

## User Stories

1. As the owner, I want dragging the shared edge of two zoned windows to move the split between them, so that I can size a workspace without build mode.
2. As the owner, I want the split to stick to halves, thirds and quarters when I drop near one, so that common splits are exact.
3. As the owner, I want the other windows of the changed zones to follow at once, so that no gap or overlap is left.
4. As the owner, I want ⇧ while resizing, or a resize by the screen's edge, to unsnap the window as today, so that I can still place a window freely.
5. As the owner, I want the new split kept for that workspace and that display when I switch away and back, so that I size it once.

## Implementation Decisions

- **Divider geometry (Issue 01).** A pure function in `ZoneGeometry`, on `[ZoneRect]`: given a zone, one of its edges and a new position (a fraction of the visible frame), it returns the zones with that edge's divider moved, or nil when the edge lies on the border (0 or 1).
  - The divider is found from the zone's edge: every zone edge on the same line (within a small epsilon) that overlaps it with positive length, then every edge that overlaps one of those, until nothing is added. Zones that only touch the run at a corner are not in it. Halves and 60/40: the one middle line. Quarters: moving the top-left zone's right edge moves only the top row's divider. Priority: moving the large left zone's right edge moves the line of both right zones.
  - Magnet: a position within `DragTuning`'s magnet distance of 1/4, 1/3, 1/2, 2/3 or 3/4 becomes that value; otherwise it stays where it was dropped.
  - Clamp: no zone of the run ends up narrower than a minimum side (Plonk's `minSide`, 0.1); the position stops at the limit rather than refusing.
  - Plonk's editor moves one zone at a time (`Zones.swift:231`, `adjust`), not a divider. Its `grid`, `minSide` and `snapValue` may be copied with attribution (ADR-0008); the run of edges is new. The zone layout editor reuses this function for its divider drags (`.scratch/zone-layout-editor/` Issue 04, which also corrects the note on Plonk: its editor canvas does move every zone on a divider, `ZoneCanvas.swift:27-30`; only its keyboard `adjust` moves one zone).
- **Drop rule (Issue 02).** In `drop()` (WorkspaceState+Pointer.swift:46-74), a `.resizing` drag without ⇧ of a member whose placement in the current configuration is `.zone` on the main display:
  - The moved edges are the ones whose coordinate differs between `Grab.startFrame` and `Grab.frame` by more than `sizeTolerance`. Which edge of the zone each one is comes from the zone, not from the window's position, so a window that was not exactly at its zone frame still resolves.
  - Each moved edge that is interior to the layout moves its divider (Issue 01) to the window's dropped edge, as a fraction of the main display's visible frame. Outer edges moved in the same resize are ignored: the window goes back to its zone frame.
  - With at least one interior edge moved: the workspace's zone layout for the main display in the current configuration is replaced, the member keeps its zone placement, and every shown member of the active workspace placed in a zone whose rect changed, the dropped window included, gets a `restore` to its new zone frame in one batch. Zone ids are kept, so placements and other configurations are untouched.
  - With no interior edge moved, or with ⇧: a free placement at the dropped frame, as today.
- An app that refuses the new size (a minimum width) is not handled: its window may overlap its neighbour until the next switch or arrange. Rare, visible and recovered by a switch, so no reconciliation is added.
- Only the active workspace's layout on the main display changes; templates, other workspaces and other display configurations keep theirs.

## Testing Decisions

- Issue 01: table tests (SW-20) of the divider function over the built-in templates, the magnet, the clamp and a border edge (nil), with the invariant that the result tiles the same area as the input (no gap, no overlap).
- Issue 02: reducer tests (SW-23) in a new `ZoneResizeTests.swift`, built like `DropTests.swift`: a resize of the middle edge on Halves, Quarters' top row, Priority's column line, an outer edge, ⇧, and a corner resize with one interior and one outer edge; each checks the layout, the placements, the restores and the invariants.
- Real windows and the feel of the magnet are checked by the owner (SW-24, Issue 03).

## Out of Scope

- Moving a divider with the keyboard, or from build mode's panel.
- Resizes that do not come from a drag (apps resizing themselves, keyboard window tools): OQ-12 is unchanged for them.
- Reacting to an app that refuses the size.
- Several displays (MVP 03): the main display only, as everything before MVP 03.

## Tickets

In [`issues/`](issues/): 01, then 02, then the owner's check 03.

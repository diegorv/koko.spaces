# 12. The zone editor edits a draft, and a zone layout may have holes

Status: accepted, 2026-11-23. Amends UX decision 1 (`docs/decisions/ux-decisions.md`) and the "layout stays a tiling" rule (`GLOSSARY.md`, "Divider").

## Context

The owner wants a visual zone layout editor (`.scratch/zone-layout-editor/spec.md`). Two rules of koko get in its way.

- **UX decision 1: "There is no Save button or step."** Everything persists as it happens. An editor that applied each click at once would move every window of the workspace on every split, re-place apps that refuse a zone size on every edit, and need a snapshot of the layout and every placement so that Esc could undo. Plonk's editor, which the owner validated, keeps a draft and applies it on Save & Apply.
- **A zone layout is a tiling.** Built-in templates cover the visible frame with no gap, and the divider math assumes it. Deleting a zone can leave a space that no neighbour fills cleanly: a T-junction, or a pinwheel. Refusing such a delete makes some shapes impossible to reach. Growing a neighbour into a non-rectangle is not representable.

## Decision

- **The zone editor edits a draft.** No window moves and nothing is written while it is open. Done applies the draft to the workspace in one event: windows move once and settings.json is written once. Esc discards it. The draft is transient Engine state, not core state, and is not persisted. A change under it (a display configuration, the build display, its workspace or variant, build mode ending) discards it with a HUD. Everything outside the editor keeps UX decision 1.
- **A zone layout may have holes.** A delete that no neighbour, or row or column of neighbours, can fill leaves the space empty. The deleted zone's windows become free placements at their current frame, and its seats are dropped. Built-in templates still tile.

## Consequences

- UX decision 1 holds everywhere but inside the editor. Done is not a Save step for the workspace: it ends an edit session the user opened.
- Code must not assume a layout covers the visible frame. Three places change with the editor's Issues:
  - `ZoneLayout.zone(overlappingMost:)` returns nil when nothing overlaps, instead of the first zone, and its callers fall back to a free placement.
  - `movingDivider` stops a zone at the next zone across a hole, instead of letting it overlap.
  - The glossary's "the layout stays a tiling" is limited to built-in templates.
- Two invariants come with delete: every zone placement names a zone of its layout, and zone ids are unique within a layout.
- A window dropped over a hole is a free window, as anywhere outside a zone.

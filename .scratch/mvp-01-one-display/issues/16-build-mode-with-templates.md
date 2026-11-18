# 16: Build mode with templates

**What to build:** ⌃⌥⌘M, or "Arrange this workspace" in the menu, puts the desk into build mode for the active workspace, on the real desktop: the main display's zones are drawn with their numbers, and a small floating panel shows the editable workspace name and the built-in templates. Picking a template changes the zones at once and moves windows already in zones to the closest zone, and dragging a window onto a zone snaps it and adds it to the workspace, as does opening a new window (Spotlight keeps working, because Return is never taken). Done or Esc leave build mode, with everything already saved.

**Blocked by:** 07, 13, 15

**Status:** resolved

**Notes:**

- **Core**, as in the spec's "Core rules" table:
  - `setBuildMode(Bool)`: entering sets the view to building without moving anything; leaving sets it to normal. Any switch also ends build mode.
  - `chooseTemplate(layout, on: display)` copies the template into the active workspace's arrangement for that display (UX-8). Each zone-placed member on that display moves to the new zone with the largest overlap with its old zone, and shown windows are restored there. Free placements do not move.
  - `rename(workspace, to:)`: whitespace is trimmed, an empty name is refused, and the number never changes.
- **Projections**:
  - The build-mode panel model holds the name, the number, and the seven built-in templates in order, with the current one marked when the zone layout equals a template.
  - The zone overlay model, in the building view, shows the zones with their numbers with no drag, and still highlights the zone under a dragged window.
- **Panel** (SW-17): an AppKit-owned, floating, non-activating panel created by the composition root, hosting SwiftUI content. It can take key focus when the user clicks the name field.
- **Hotkeys**: ⌃⌥⌘M toggles build mode and joins the bindings table. Esc is registered as a global Carbon hotkey only while build mode is on, so it works whatever app is focused, and it leaves build mode. Return is never registered: it would stop Spotlight from opening an app while the user builds (story 34) [OQ-13]. Issue 17 keeps Esc unregistered while the name prompt is open.
- **Menu**: "Arrange this workspace" with "⌃⌥⌘M".

**User stories:** 28, 29, 30, 31, 32, 33, 34, 36, 37, 38.
**Glossary:** build mode, build-mode panel, zone, zone layout, template, snap, arrangement, active workspace, bindings table, zone overlay.
**Rules:** SW-8, SW-17, SW-18, SW-20, SW-23, SW-40; ADR-0002.

- [x] Reducer tests: `setBuildMode(true)` sets the building view and returns no effects; `setBuildMode(false)` returns to normal; a switch while building ends build mode.
- [x] Reducer tests for `chooseTemplate`: going from Halves to Thirds moves a window in the right half to the zone with the largest overlap (the right third) and returns one restore to that zone's frame; a free-placed window does not move; another workspace's zone layout and the built-in template are unchanged.
- [x] Reducer tests for `rename`: the number is kept, surrounding whitespace is trimmed, and an empty or blank name is refused.
- [x] Zone overlay model tests: in the building view the zones show with their numbers with no drag, and dragging still highlights the zone under the cursor.
- [x] Build-mode panel model tests: it shows the name, the number and the seven templates in order, and marks the current one only when the zone layout equals that template.
- [x] A bindings-table test: ⌃⌥⌘M toggles build mode. An Engine test with a fake hotkey service: Esc is registered on entering build mode and unregistered on leaving it, pressing it leaves build mode, and Return is never registered.
- [x] The random-sequence generator includes `setBuildMode`, `chooseTemplate` and `rename`, and the invariants hold.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-18, branch `issue/16-build-mode-with-templates`: build mode (⌃⌥⌘M, Esc to leave), build-mode panel with the seven templates and workspace rename, zones shown in the building view, `chooseTemplate` re-snapping windows by largest overlap. Review round 1: APPROVED (fixes: exact-tie test for overlap, panel commits typed name on Return/focus loss/close, invariant checks added to tests, release gate item 3 extended). Review round 2: APPROVED (one nit on the panel doc comment, not fixed: ship only). Full suite at d71b275 passed (exit 0, none failed); typecheck and lint passed.

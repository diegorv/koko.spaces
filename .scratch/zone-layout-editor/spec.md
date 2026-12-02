# Zone layout editor

Status: needs-triage (proposed editor)

The owner wants a visual zone layout editor in koko (2026-11-23). Today a zone layout comes only from a template, and the only way to reshape one is to resize a zoned window by a shared edge ([resizing zoned windows](../../docs/spec/zone-resize.md)). A shape no template has, such as a column split top and bottom, cannot be made at all.

This replaces the [archived MVP 04 editor Issue](../archived/mvp-04-edit-and-share/issues/01-zone-layout-editor.md), which predates variants, seats, accordion zones and build mode on several displays. Two multi-agent reviews of that Issue are in `work/`. `work/review.md` holds 103 confirmed findings with path:line evidence, and `work/open-items.json` holds the checks behind the decisions below. The reviews ran before the owner answered, so where they disagree with this spec, this spec wins.

The owner corrected the earlier decision against a visual editor in the [archived aeroespace-fork spec](../archived/aeroespace-fork/spec.md#decision-2026-11-23). At the time, the owner had only one preset and had yet to use koko daily.

## Problem Statement

The owner builds workspaces from templates (Full, Halves, Thirds, 60/40, 40/60, Quarters, Priority) and tunes the proportions by resizing windows by their shared edge. Their own previous editor (aeroespace-space) let them draw any split, see which app goes where, and read exact sizes. koko can do none of that. A shape outside the seven templates, or a divider between two empty zones, cannot be reached.

## Solution

In build mode, an "Edit zones…" button in the build panel opens an editor over the build display's visible frame. It draws the zones of the workspace shown there, for the active variant and the display configuration in use. The user splits zones by clicking, deletes them, and drags dividers. The editor keeps a draft and moves no window. Done applies the draft to the workspace in one event: windows move once and the settings are written once. Esc discards the draft and leaves the user in build mode as before.

The pure geometry is ported from Plonk's zone editor (MIT, ADR-0008). The editor UI is new.

## Owner decisions, 2026-11-23

All taken from the recommendations in the decision survey. Each records why.

Editing model:
1. **A draft, applied on Done.** No window moves while editing. Done applies the draft once, and Esc discards it. Why: windows would otherwise jump on every click, apps that refuse a zone size would fight every edit, and Esc would need a snapshot of the layout and every placement. Plonk's editor already works this way. This is an exception to UX decision 1, "no Save step", recorded in [ADR-0012](../../docs/adr/0012-zone-editor-draft-and-holes.md). Outside the editor, everything still saves as it happens.
2. **Esc discards the draft and stays in build mode.** While the editor is open, the build-mode Esc hotkey is taken off, the way a name prompt does today, so the editor receives Esc.
3. **Every global hotkey is suspended while the editor is open**, the same way they are while a Settings row records a hotkey. Why: the draft never points at a workspace that changed under it. To switch workspaces, the user closes the editor first.
4. **A change under the editor discards the draft with a HUD** ("Zone edit discarded: displays changed"). This covers a change of display configuration (a plug, an unplug or a lid close, which do not end build mode today), a change of the build display, a change of the workspace it shows or of its active variant, and build mode ending. Why: it is simple and safe, and such a change in the middle of an edit is rare.
5. **Entry: an "Edit zones…" button in the build panel.** The editor covers the build display only, one display at a time. To edit the other display, the user moves build mode there and opens the editor again.

Shape rules:
6. **Split.** A click splits a zone top and bottom, and a right-click or ⇧-click splits it left and right. The cut is rounded to the nearest 0.05 of the display, and a cut that leaves either side under 0.1 is refused (Plonk's `split`). The top or left half keeps the zone's id, windows, seats and accordion mark. The new half gets a fresh id, starts empty and unmarked, and goes last in the zone order.
7. **Holes are allowed.** Deleting a zone grows a neighbour that cleanly fills the space, or a whole row or column of neighbours. When none does, the space stays empty (Plonk's `removeAndHeal`). Plonk's order breaks ties: the neighbours on the left first, then right, top, bottom. The layout is no longer always a tiling. This is recorded in ADR-0012.
8. **A deleted zone's windows and seats.**
   - When zones grew, they go to the grown zone that overlaps the deleted zone most (first in layout order on a tie). Seats are appended without duplicates.
   - When it leaves a hole, its windows become free placements at their current frame, so nothing moves, and its seats are dropped.
   - Its accordion mark is dropped either way.
9. **The last zone cannot be deleted.** The delete control shows only with two zones or more.
10. **Zones are renumbered after a delete.** Zone k+1 to n become k to n−1, and their ⌃⌥⌘F-n keys change with them. Seats and windows follow the zone by id, so none of them changes zone.
11. **A divider next to a hole stops at the next zone's edge.** It never grows a zone over another one. This also fixes window-edge resize, which today can make zones overlap across a hole.

Dividers and precision:
12. **Magnet.** The editor snaps to 1/4, 1/3, 1/2, 2/3, 3/4 and to the edges of the other zones, within 12 pt, which is the same pull on every display. Window-edge resize keeps its owner-checked 0.02 magnet unchanged.
13. **A live "51.6% · 780 pt" label on each side of a dragged divider.** There is no typed field for now.

What the editor shows:
14. **Read-only content.** Each zone shows its number, its accordion mark (↔ or ↕), and the icon and name of each app seated there, as Done will leave it. Editing seats in the editor is out of scope.

Scope and order:
15. **Prerequisites: the MVP 01 gate and zone resize, both done.** The archived Issue's "release gates of MVP 01 to 03" named plans that were never built in that form. The separate [MVP 03 two-display hand check](../outdated/mvp-03-multi-display-17-two-display-hand-check-and-spec.md) is now marked `wontfix`.
16. **The daily-workflow prerequisites are resolved.** They covered [apps that refuse their zone size](../archived/daily-workflow-gaps/issues/17-an-app-that-refuses-its-zone-size-is-reported.md), [apps that open away from their seat](../archived/daily-workflow-gaps/issues/18-a-seated-app-that-opens-elsewhere-goes-to-its-seat.md) and [how a variant without seats fills its zones](../archived/daily-workflow-gaps/issues/19-a-variant-without-seats-spreads-windows-over-its-zones.md). The last rule also governs empty zones the editor will create.
17. **No keyboard editing in the first version** (Plonk's `adjust`, Tab and arrows).
18. **Slices:** the editor with split first, then delete, then divider drags, then the zone content (below).
19. **Decisions recorded in ADR-0012.**

## Slices

| # | Issue | After it, the user can |
|---|---|---|
| 01 | [The zone editor splits zones](issues/01-the-zone-editor-splits-zones.md) | open the editor from build mode, split zones by clicking, apply with Done, discard with Esc |
| 02 | [Hand check: the zone editor on this Mac](issues/02-hand-check-the-zone-editor-on-this-mac.md) | (ready-for-human) confirm the first clickable koko window behaves on both displays before more is built on it |
| 03 | [The zone editor deletes zones](issues/03-the-zone-editor-deletes-zones.md) | delete a zone; neighbours grow or a hole stays; windows and seats follow the rules above |
| 04 | [The zone editor drags dividers](issues/04-the-zone-editor-drags-dividers.md) | drag any divider, including between empty zones, with the magnet and a % · pt label |
| 05 | [The zone editor shows what each zone holds](issues/05-the-zone-editor-shows-what-each-zone-holds.md) | see each zone's number, accordion mark and seated apps as Done will leave them |

## Implementation Decisions

- **The draft lives outside the reducer.** It is an Engine property marked "Not core state", like `renaming` and `isRecordingHotkey`. Not persisted, it does not survive a relaunch. It names its target: the build display, the workspace shown there, its active variant and the current configuration. It also holds the draft zones, each a rect with the `ZoneID` it came from, or no id for a new zone.
- **Done sends one event,** `applyZoneLayout`, carrying the target and the draft zones. The reducer:
  - checks the target still holds (build mode on that display, same workspace, variant and configuration), else changes nothing;
  - checks every rect is in bounds, at least 0.1 on each side, and overlaps no other;
  - mints ids for new zones with `nextIDs`;
  - keeps each kept zone's id and accordion mark;
  - handles removed ids by decision 8;
  - stores the new `ZoneLayout(zones:)`;
  - restores the shown, not-left-alone windows of changed zones in window-key order.

  It never calls `Arrangement.replaceZones` or `chooseTemplate`, which re-mint every id and remap every window by overlap. A 50/50 to 80/20 change would then send the right zone's windows to the left zone. The restore loop is shared with `moveDividers` (`Sources/KokoCore/Drag/WorkspaceState+Pointer.swift`), not copied.
- **One rule for both the editor and the reducer.** What happens to a deleted zone's windows and seats is a pure function in KokoCore. The editor's preview (Issue 05) and the reducer's Done both use it, so what the user sees is what Done does.
- **The settings write needs no new code.** The Engine already mirrors the variants into settings.json after every event.
- **Frame basis.** Zone fractions are of `Display.visibleFrame`, which already has the menu bar, the Dock and the bar's top inset taken off. The editor draws over that frame, not over `NSScreen.visibleFrame` as Plonk does.
- **Platform surface.** The editor is koko's first window that takes clicks over a display. It is a borderless, non-activating `NSPanel` that can become key (SW-17), like the name prompt, above the zone overlay. While it is open, the pointer service arms no drag, so a click on the editor, or windows moving on Done, cannot turn into a drop.
- **From Plonk** (`references/Plonk/App/Sources/plonk/`, MIT, ADR-0008 and SW-44):
  - Ported: `Zones.swift` `split`, `snapValue`, `grid` (Issue 01) and `removeAndHeal` (Issue 03), the neighbour-edge part of `magnet` (Issue 04), and their tests in `ZoneGeometryTests.swift`. Also `RightClickCatcher.swift`, only if SwiftUI on macOS 26 does not report a right-click itself.
  - Copied as behaviour, not code: click and right-click split, a 12-pt band to grab a divider, the display border is not a divider, a drag that would overlap is ignored, and a draft that only Done applies.
  - Not ported:
    - `FullscreenZoneEditorView` is tied to Plonk's `AppModel`, zone names, per-layout gaps and zone sets.
    - `ZoneCanvas`'s drag code sits in the view, untested. koko's pure, owner-checked `ZoneGeometry.movingDivider` replaces it.
    - Plonk's 11 magnet stops would break `ZoneDividerTests` (0.42 would snap to 0.4).
    - `adjust` and `ZoneKeyCatcher`, because keyboard editing is out of scope and the catcher works around macOS 13.
    - Zone names, gaps and colours. koko has its own palette.
- **Two new invariants** come with Issue 03, when zones can disappear: every `.zone` placement names a zone of its layout, and zone ids are unique within a layout.

## Testing Decisions

- Geometry: Plonk's ported tests, plus table tests over the built-in templates (SW-20). For every row, the result is in bounds, with no overlap and no zone under 0.1.
- Reducer: `(state, event) -> (state, effects)` for `applyZoneLayout` (SW-23), with the invariants after every step. `RandomEvents` gets an `applyZoneLayout` branch, and `RandomSequenceTests` checks it fires for every seed (SW-47).
- Engine: the draft's lifecycle (opening suspends hotkeys, a configuration change discards it with a HUD, Done sends one event and writes settings.json once) through the existing fakes.
- For each slice that changes the desk, follow the [issue tracker’s E2E sign-off](../../docs/agents/issue-tracker.md#e2e-sign-off-for-issues-that-touch-the-desk). Put one `E2E:` line in the Issue’s acceptance criteria naming the runnable scenarios that exercise the affected behavior. Existing regression coverage includes [`zones-01`](../../e2e/scenarios/zones/zones-01-fiddling-with-the-split.scenario.ts) for resizing a zoned window by its edge and [`zones-02`](../../e2e/scenarios/zones/zones-02-rearranging-by-hand.scenario.ts) for moving windows between zones or floating them.
- Neither scenario opens the proposed editor. Until a runnable scenario covers an editor action, verify that action on the installed build. [Issue 02](issues/02-hand-check-the-zone-editor-on-this-mac.md) gives the first checks for split, Done and Esc, hotkeys, panel alignment on both displays and discarding the draft on unplug. As each slice ships, record its hands-on procedure in [Manual checks](../../docs/manual-checks.md) and link the relevant check from the Issue. After merge, record the owner’s run report, scenario verdicts and hands-on results in the Issue before resolving it.

## Out of Scope

- Keyboard editing.
- Editing seats or choosing apps in the editor.
- Zone names and gaps.
- A typed percentage field.
- Editing a variant that is not active, or a display configuration that is not connected.
- An editor on every display at once.
- Deleting your own templates (a possible companion Issue).
- Size warnings for apps that refuse a zone (covered by [daily-workflow-gaps Issue 17](../archived/daily-workflow-gaps/issues/17-an-app-that-refuses-its-zone-size-is-reported.md)).

## Records changed with this spec

- `docs/adr/0012-zone-editor-draft-and-holes.md` (new).
- The [aeroespace-fork spec](../archived/aeroespace-fork/spec.md) records the correction to the 2026-11-23 decision.
- `docs/decisions/future-candidates.md`: the editor rows marked superseded.
- `docs/decisions/ux-decisions.md`: decision 1 points at ADR-0012.
- The [archived zone-resize spec](../archived/zone-resize/spec.md) points to this editor plan.
- The archived Issue: a Comments line pointing here.

`GLOSSARY.md` and `docs/spec/` describe the app as built, so each Issue updates them when it ships.

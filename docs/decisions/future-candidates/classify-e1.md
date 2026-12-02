# Classification, group e1: mvp-04-edit-and-share Issues 01 and 02, and spec items with no Issue

This classification records the November 20, 2026 review. “Today,” feature gaps, dependencies and costs below refer to the implementation at [`5e6579f7`](https://github.com/diegorv/koko.spaces/commit/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f).

The review used the [MVP 04 spec](../../../.scratch/archived/mvp-04-edit-and-share/spec.md), Issues [01](../../../.scratch/archived/mvp-04-edit-and-share/issues/01-zone-layout-editor.md), [02](../../../.scratch/archived/mvp-04-edit-and-share/issues/02-save-layout-as-template.md), [03](../../../.scratch/archived/mvp-04-edit-and-share/issues/03-shared-windows.md), [04](../../../.scratch/archived/mvp-04-edit-and-share/issues/04-cycle-windows-in-a-zone.md), and the [template-with-apps Issue](../../../.scratch/archived/mvp-02-templates-with-apps/issues/01-save-and-apply-a-template-with-apps.md). Issues 03 and 04 were read to establish their scope. The reviewers also consulted the working ledger and the owner’s roadmap decisions 3, 3-interim, 4c, 9b and 12 and plan answers E15 and E16. The archive omits the ledger. The [Further Notes](../../../.scratch/archived/mvp-04-edit-and-share/spec.md#further-notes) identify the owner records outside this repository.

The implementation references were the [as-built index](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/README.md), [build mode and templates](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/build-mode-and-templates.md), [zone resize](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/zone-resize.md), [cycling windows in one zone](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/zones-drag-and-snap.md#several-windows-in-one-zone) and the [glossary entries for Template and Zone layout editor](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/GLOSSARY.md).

### mvp-04-edit-and-share / 01-zone-layout-editor.md: Zone layout editor

Class: bundled.
- Core part (split a zone in two, delete a zone and let its neighbour fill the gap, zone ids kept): `discuss`
- Extra part A (the divider drag in the editor, with the magnet at halves, thirds and quarters): `already covered`
- Extra part B (a separate full-screen editor window, with Esc going back to the layout the editor opened with and Done closing it): `too complex`
- Extra part C (dividers that also stick to neighbouring edges; right-click versus ⇧-click split variants): `corner case`

Reviewer: Extra part B `too complex` → split. The clickable surface (a full-screen editor window, or clickable zones in build mode) is not optional: split and delete need somewhere to take the click, and today's overlay is click-through, so that cost belongs to the core part. What remains extra is the Esc revert snapshot, its clash with build mode's Esc (B17) and Done: `corner case`, because it only helps when an edit is regretted, and re-picking a template is a visible, recoverable way back.

Reviewer note: Extra part A is `already covered` only "enough". Today a divider moves only by resizing a window whose zone sits on that divider, so a divider between two empty zones cannot be moved, and there is no way to move one from the panel ([zone-resize.md, Not covered](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/zone-resize.md#not-covered)). Fine for a personal tool; worth one line if the editor is discussed.

Reviewer note: is the core part really everyday? Editing a layout is a setup action done a few times per workspace; what is everyday is living in the resulting layout. The problem statement says the owner validated drawing his own layouts in the proof of concept, which supports keeping `discuss`, but the first question stays the one below (has a shape actually been missing?).

What the user gets: zone shapes no built-in template has (say, a left column split top and bottom next to one tall right zone, or three rows), drawn on the real display and live on the active workspace right away.

Today (as-built): build mode offers only the seven built-in templates (Full, Halves, Thirds, 60/40, 40/60, Quarters, Priority). The one hand edit is moving a divider: resize a zoned window by a shared edge and the whole divider moves, with the magnet at 1/4, 1/3, 1/2, 2/3 and 3/4, a minimum zone of 0.1 of the screen, zone ids kept, saved per workspace and display configuration, in build mode too ([zone-resize.md, "Resizing a zoned window by a shared edge moves the divider"](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/zone-resize.md#resizing-a-zoned-window-by-a-shared-edge-moves-the-divider), "The magnet pulls the divider…", "Moving a divider works in build mode too"). Splitting, deleting or drawing zones is listed as missing ([build-mode-and-templates.md, Not covered](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/build-mode-and-templates.md#not-covered)). There is no undo for a template choice either: picking the old template again restores its zones, but windows land by overlap. The zone overlay is click-through ([build-mode-and-templates.md, "Zones stay drawn during build mode"](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/build-mode-and-templates.md#zones-stay-drawn-during-build-mode)).

Cost signals:
- New UI: a full-screen window that takes clicks over the display, replacing today's click-through overlay. It has to coexist with the build-mode panel, real windows underneath, and focus.
- New pure geometry: split and remove-and-heal do not exist in `ZoneGeometry` (only `ZoneGeometry+Divider.swift` does; spec note C13). Heal has to choose which neighbour grows when several touch the deleted zone. Plonk's tests help here.
- New transient state: the snapshot the editor opened with, kept out of `state.json` (C12), plus a decision on what Esc does. Esc is already build mode's global hotkey for leaving (B17; [build-mode-and-templates.md, "Leaving build mode"](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/build-mode-and-templates.md?plain=1#L15-L19)), so the editor adds a third Esc meaning next to the name prompt's.
- One reducer event per divider drag on release, with the view previewing the drag (C12).
- Members of a deleted zone have to move to the zone that grew.
- Hand checks are needed for the feel of the magnet and the clicks. Blocked behind the release gates of MVP 01 to 03.

Why this class: the real gap compared with today is zone shapes, not proportions. Divider moves with a magnet already ship and pass hand checks, so the editor's divider drag duplicates them. Split and delete are a small, pure, table-testable addition, and that is the part worth asking the owner about: has he actually missed a layout shape since MVP 01, or do the seven templates plus divider moves do the job? The separate full-screen editor with an Esc revert snapshot adds a new window mode, a transient state and a third Esc meaning, mainly to make experiments safe. That is out of proportion for an action done a few times per workspace. Snapping to neighbouring edges only matters when you draw many uneven zones.

Simpler alternative: in order of cost:
1. Add the missing shapes as more built-in templates (for example a mirrored Priority, a 2×3 grid, 25/50/25). There is no new UI, and templates are a table in `BuiltInTemplates.swift`.
2. Put split and delete in build mode itself: a small control per drawn zone, or keys on the zone under the cursor. Reuse the divider move by window resize, as it works today, and skip the editor window and the Esc snapshot. Picking a template again is the escape hatch, as it is today.

Reviewer note: alternative 2 is cheaper than the editor mainly by skipping the snapshot and a separate window mode. A per-zone control still needs a clickable layer over real windows, which today's click-through build-mode overlay is not. Keys on the zone under the cursor avoid that, but need new key codes in `Hotkey.keyCodes`, as Issue 04 does. Alternative 1 (more built-in templates) is the only one with no new UI.

Depends on: [MVP 01 Issue 16](../../../.scratch/archived/mvp-01-one-display/issues/16-build-mode-with-templates.md) (build mode, shipped) and [zone-resize Issue 01](../../../.scratch/archived/zone-resize/issues/01-divider-geometry.md) (divider geometry, shipped). The owner's roadmap order puts this after MVP 03 (roadmap decision 9b, resulting order).

### mvp-04-edit-and-share / 02-save-layout-as-template.md: Save a zone layout as a template

Class: `already covered`. This means covered by another plan, not by the app: the Issue is `wontfix`, and nothing is to be built in this folder.

Reviewer note: the brief defines `already covered` as "the as-built spec shows it exists", and it does not: saving a layout is listed as not built. Kept because no class fits a moved Issue, but rankers should not list this as something the app already does. The need itself is judged with mvp-02-templates-with-apps #01.

What the user gets: nothing from this Issue. "Save as template" (zone layout plus the app of each zone, per display configuration) lives in [MVP 02’s template-with-apps Issue](../../../.scratch/archived/mvp-02-templates-with-apps/issues/01-save-and-apply-a-template-with-apps.md).

Today (as-built): only the seven built-in templates exist. A layout changed by a divider move cannot be saved or reused in another workspace ([build-mode-and-templates.md, Not covered: "Saving a layout as your own template"](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/build-mode-and-templates.md#not-covered)).

Cost signals: none here. All of the cost is in mvp-02-templates-with-apps #01: a new settings file, the template codec, apps per zone, and the missing-member machinery from MVP 02.

Why this class: the owner moved the work ahead of MVP 03 (roadmap decision 9b) and said it does not wait for the editor (4c). The Issue file records the close. At review time, the ledger listed 02 as `todo` and "Blocked by 01", contradicting both the Issue file (`wontfix`) and decision 4c. The reviewer flagged that discrepancy because a batch run could pick up the closed Issue. A note for whoever classifies mvp-02-templates-with-apps #01: divider moves already produce layouts that are not templates, so "save the layout only" has some value even without the editor or apps.

Simpler alternative: none needed. Close the ledger row as `wontfix` to match the Issue.

Depends on: none. The moved work depends on MVP 02 being released.

## Spec items with no Issue

Mapping of every user story and requirement in `spec.md` to an Issue:

| Spec item | Covered by |
| --- | --- |
| Stories 1 to 5 (editor, split, delete-and-heal, live edits with Esc and Done, stable ids) | Issue 01 |
| Story 6 (save as template) | Moved to mvp-02-templates-with-apps #01 (Issue 02 is `wontfix`) |
| Stories 7 to 9 (share by modifier or "Share", switch refit, ✕ unshares) | Issue 03 |
| Story 10 (cycle the windows of a zone) | Issue 04 |
| "At least one workspace" invariant; ⌘Tab prefers the most recently active workspace (with C15's separate recency store) | Issue 03 |
| OQ-14 share modifier; B16 (no drag source for share-on-drop) | Issue 03's open item |
| B17 (what Esc does in the editor) | Issue 01 (it states "Esc reverts"; the clash with build mode's Esc is not settled) |
| C14 (cycle key and order) | Issue 04 |
| Release gate items 1 to 3 | Hand checks for Issues 01, 03 and 04 |

These remain: requirements in Further Notes that the owner answered, or that are assigned to Issue 03, but that no Issue file states.

### mvp-04-edit-and-share / spec Further Notes, roadmap decision 3: applying a template shares a window that is open in another workspace

Class: `corner case`
What the user gets: when you apply a user template with apps and one of its apps already has a window in another workspace, that window is shared into the workspace being set up, not left out.
Today (as-built): user templates with apps do not exist. The interim plan (roadmap decision 3-interim, mvp-02-templates-with-apps #01) leaves the window where it is, leaves its zone empty and reports the app. In build mode the user can already pull that window in with ⌘Tab or a Dock click, which moves it rather than sharing it ([build-mode-and-templates.md, "Bringing a window from another workspace with ⌘Tab or the Dock"](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/build-mode-and-templates.md?plain=1#L93-L97)).
Cost signals: needs sharing (Issue 03) and templates with apps (mvp-02-templates-with-apps #01) to exist. It adds one more path that assumes one owner per window to the R6/B15 list. Issue 03's text does not mention it, although the spec says "Issue 03 also takes over a template apply".
Why this class: it fires only when applying a template whose app is open elsewhere, which is a setup moment rather than daily use. The interim behaviour is visible (a report) and easy to recover from (⌘Tab in build mode). It is worth building only if sharing itself is built, and then it is a small extra row.
Simpler alternative: keep the interim "leave and report" for good.
Depends on: Issue 03 and mvp-02-templates-with-apps #01.

### mvp-04-edit-and-share / spec Further Notes, A5 with E15 and E16: shared windows and missing members

Class: `corner case`
What the user gets: a defined outcome when a shared window is dropped on another display, which makes it missing in every workspace that holds it or only in the active one (E15). Also a defined re-match when the app of a missing member that sits in two workspaces relaunches (E16: one-to-one re-match gives way to sharing).
Today (as-built): there is no sharing and no missing members. A window dropped on another display leaves every workspace ([zone-resize.md, Multiple displays](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/zone-resize.md#multiple-displays)). An app that quits is forgotten ([Windows come and go, “An app that quits”](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/windows-come-and-go.md#an-app-that-quits-every-window-is-forgotten)).
Cost signals: crosses three features (sharing, MVP 02's missing members and re-match, MVP 03's displays). Each needs a new reducer row and invariant cases in the random-sequence generator. One choice (every workspace or the active one) is still open.
Why this class: it applies only to a window that is shared, then dragged to a second display or has its app relaunched. Each step is uncommon, and together they are rare. Without a rule the outcome is a visible, recoverable glitch (the window has to be placed again by hand).
Simpler alternative: make a shared window's membership collapse to the active workspace whenever it goes missing or changes display (one rule, no per-workspace bookkeeping).

Reviewer note: this unit exists only if Issue 03 is built as real sharing. With the "always visible" app list alternative (see the A4 and R6/B15 unit below and group e2), these rows disappear entirely.
Depends on: Issue 03, mvp-02-apps-come-back #01, #03, #06 and #09.

### mvp-04-edit-and-share / spec Further Notes, A4 and R6/B15: refit rule and one-owner code paths for sharing

Class: `too complex` as a separate unit. It is the hidden cost of Issue 03, not a feature of its own.
What the user gets: nothing on its own. It is the work Issue 03 needs to be correct: a new switch rule that refits a shared window already on screen to the target's placement (today `assertDesk` leaves a shown member where it is), the invariant "no workspace holds two members of one window", and a decision plus a test for each path that assumes one owner per window (activation, `markFocused`, `bringIntoActiveWorkspace`, `sendFrontWindow`, `delete`, `cancelNewWorkspace`, `followComebacks`, a drop on another display, re-match).
Today (as-built): every tracked window belongs to exactly one workspace. Switching restores members of the target and parks the others.
Cost signals: about nine code paths to decide and test, one new invariant, and a membership helper whose timing is still open (roadmap decision 12). The spec says Issue 03 "may split (1 Issue becomes 2-5)". None of this is in Issue 03's text.
Why this class: it is listed here so the group that classifies Issue 03 sees the real size. The everyday need behind sharing (a chat or music window in several workspaces) is real, but this list shows the cost is several Issues of invariant work. A much cheaper alternative exists for the common case.
Simpler alternative: an "always visible" app list (one window, never parked, shown in every workspace). The [as-built index](https://github.com/diegorv/koko.spaces/blob/5e6579f7c5d2bd1bf66a3c23e713af675d6fe28f/docs/spec/README.md#capabilities) lists "No ignore list or 'always visible' apps" as a gap, and the spec's Out of Scope "pinned apps" is the same idea. Its limit: one shared frame instead of one per workspace.
Depends on: Issue 03.

Reviewer note: the two halves of this unit are not alike. A4 (refit a shown shared window to the target's placement) is optional: with one placement for every holder no refit is needed, so `too complex` fits. The R6/B15 one-owner paths cannot be dropped while keeping sharing: `delete`, `cancelNewWorkspace`, activation and the rest must each be decided, or memberships go wrong. Read `too complex` here as "the price of Issue 03's core", not as a part that can be cut on its own. Group e2 lists the same paths as a droppable `corner case` (Issue 03, extra part E); its reviewer split them the same way.

## Group summary

| Unit | Class |
| --- | --- |
| 01 Zone layout editor | Bundled: core (split and delete, including a clickable surface to do it on) `discuss`; divider drag `already covered`; Esc revert snapshot and Done `corner case` (reviewer, was `too complex`); snap to neighbouring edges `corner case` |
| 02 Save layout as template | `already covered` (moved to mvp-02-templates-with-apps #01; the ledger row is stale) |
| Roadmap decision 3: template apply shares | `corner case` |
| A5 with E15 and E16: shared plus missing or another display | `corner case` |
| A4 and R6/B15: refit and one-owner paths | `too complex` (Issue 03's hidden cost) |

Counts (after review): `discuss` 1 (the core of 01) · `corner case` 2, plus 2 extra parts · `too complex` 1 · `already covered` 1 (moved, not built), plus 1 extra part.

Discuss first: **01's core part, split and delete zones**. Start with the cheaper question: have the seven templates plus divider moves ever left the owner without a shape he wanted? If yes, add templates or put split and delete in build mode before considering a full-screen editor.

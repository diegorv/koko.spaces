# 13: "+" with running windows, and ✕, in build mode

**What to build:** in build mode the build-mode panel gets one row per zone of the active workspace, with that zone's "+" and its members, each member with an ✕, and a "Free" row for members with a free placement (UX-12, UX-14, stories 7 and 9). The "+" opens a searchable list of running windows (UX-12, story 7); picking one sends Issue 05's place event for that window, the active workspace and that zone (UX-13, story 8). On a missing member the ✕ forgets the member; on a member with a window, whose only workspace is this one (always the case before MVP 04), it is disabled, with the hint "Send it with ⌃⌥⌘⇧1–9", so no window is ever stranded or made unmanaged (OQ-9). Apps in the "+" list are Issue 14.

- **A pure model** in KokoCore, built from the state and an injected `(BundleID) -> String?` for app names, as `BarSnapshot(state:pid:appName:)` takes it, with the bundle id standing in for a missing name. Nil outside build mode and while the name prompt is open, as `BuildModePanelModel`. One row per zone of the active workspace on the main display, current configuration, in layout order and numbered from 1 as `ZoneOverlayModel.numbers`, then the "Free" row:
  - a zone row's members, in member-id order, each with its app name, its title (the tracked window's `fingerprint.title`; for a missing member, its fingerprint snapshot's title), whether it is missing, and its ✕: enabled for a missing member, disabled with the hint "Send it with ⌃⌥⌘⇧1–9" for a member with a window;
  - the "Free" row: the members with a free placement in the current configuration, shown as in a zone row, each with its ✕; it has no "+";
  - a zone row's "+" entries: every tracked window, each with app name and title and the place event it sends for that window, the active workspace and that zone. They include the windows of other workspaces, the windows already in this workspace (a second way to change a window's zone, next to dragging) and left-alone windows (minimized, or their app hidden), which get the zone and move there when they come back (Issue 05). Picking a window into the zone it is in changes nothing (Issue 05). The entries are grouped by their workspace, in workspace-number order, as the status menu orders workspaces (by number, then creation, unnumbered ones last, Sources/KokoCore/StatusMenu/StatusMenuModel.swift:167-168); within a workspace, alphabetical by app name, then title (Issue 14: "each group alphabetical").
- It is a new model, not a wider `BuildModePanelModel` or `ZoneOverlayModel`, so neither's init nor tests change: BuildModePanelModelTests calls `BuildModePanelModel(state)` throughout, and ZoneOverlayModelTests compares whole values (Tests/KokoCoreTests/ZoneOverlayModelTests.swift:40, :60-61).
- **The ✕ event**: `memberRemoved(WorkspaceID, MemberID)` (the spec's name). A missing member leaves the workspace with its placements in every configuration, stops being the workspace's `lastFocused`, and leaves the focus history, as `forgetWindow` does for a member with a window. Whatever Issue 06 keeps on such a member (its last live binding) goes with it. A member with a window, an unknown workspace or an unknown member changes nothing (OQ-9; MVP 04 Issue 03 makes the ✕ unshare a shared window).
- **The UI**, verified by hand (SW-24): the build-mode panel (Sources/KokoSpaces/BuildModePanelView.swift) shows the rows. The "+" opens a searchable popover of its entries, filtered by app name and title as the user types: a key panel, as the name prompt is (Sources/KokoSpaces/NamePromptController.swift makes its non-activating panel key, :57-62), so its search field takes typing. Each pick and each ✕ acts only while koko is trusted, as the panel's Delete does.

**Files:** Sources/KokoCore/BuildMode/BuildModeZonesModel.swift, Sources/KokoCore/Events/Event.swift, Sources/KokoCore/Workspace/WorkspaceState+Handle.swift, Sources/KokoCore/Workspace/WorkspaceState+MemberRemoved.swift, Sources/KokoSpaces/BuildModePanelView.swift, Sources/KokoSpaces/ZonePickerController.swift, Sources/KokoSpaces/ZonePickerView.swift, Sources/KokoSpaces/KokoSpacesApp.swift, Tests/KokoCoreTests/BuildModeZonesModelTests.swift, Tests/KokoCoreTests/MemberRemovedTests.swift, Tests/KokoCoreTests/RandomSequenceTests.swift

**Files, in detail:** Sources/KokoCore/BuildMode/BuildModeZonesModel.swift (new), Sources/KokoCore/Events/Event.swift, Sources/KokoCore/Workspace/WorkspaceState+Handle.swift, Sources/KokoCore/Workspace/WorkspaceState+MemberRemoved.swift (new), Sources/KokoSpaces/BuildModePanelView.swift (the rows), Sources/KokoSpaces/ZonePickerController.swift and Sources/KokoSpaces/ZonePickerView.swift (new, working names: the "+" popover's key panel and its view, as NamePromptController.swift and NamePromptView.swift are the name prompt's), Sources/KokoSpaces/KokoSpacesApp.swift (the app-name closure), Tests/KokoCoreTests/BuildModeZonesModelTests.swift (new), Tests/KokoCoreTests/MemberRemovedTests.swift (new), Tests/KokoCoreTests/RandomSequenceTests.swift (exhaustive switches only)

**Blocked by:** 01, 05

**Status:** ready-for-agent

**Notes:**

- Why 01: the enabled ✕ acts on a missing member, which Issue 01 creates. Why 05: a picked window is placed by its event. Not 04: nothing here launches. Issue 01 also adds the closed-app policy picker to the build-mode panel and its model, so this Issue runs after it, never beside it.
- What exists at 010992d:
  - `BuildModePanelModel` (Sources/KokoCore/BuildMode/BuildModePanelModel.swift:5-33) holds the name, number, display, templates, `current` and `canDelete`; no zones, members or app names. Nil outside build mode and while the name prompt is open (:21-23).
  - The panel view (Sources/KokoSpaces/BuildModePanelView.swift:17-59): the name field, the template buttons (:33-45), Delete with a trust check (:47-49), Done (:51). The panel is a non-activating `NSPanel` (Sources/KokoSpaces/BuildModePanelController.swift:50-65), one level above the screen saver (:57), key only when a control needs typing (:59).
  - The zone overlay draws each zone with only its number, at the `.screenSaver` level, and is click-through (`panel.ignoresMouseEvents = true`, Sources/KokoPlatform/ZoneOverlay/ZoneOverlay.swift:32-33). Nothing shows members, and nothing shows missing members, in build mode.
  - App names: `KokoSpacesApp.appName(of:)` (Sources/KokoSpaces/KokoSpacesApp.swift:93-105) is passed to the Engine (:62); `Engine.appName` is internal (Sources/KokoPlatform/Engine/Engine.swift:45). The view gets the closure from the composition root, or the Engine exposes it.
  - The state knows only tracked windows (`WorkspaceState.windows`); a window on another display or not managed cannot be listed without a new observation.
  - `forgetWindow` (Sources/KokoCore/Workspace/WorkspaceState+Membership.swift:27-39) is the cleanup `memberRemoved` mirrors for a member with no window.
  - The hint: ⌃⌥⌘⇧ and a digit is `sendFrontWindow` (Sources/KokoCore/Hotkeys/HotkeyBinding.swift:21-24), and ⌃⌥⌘N is `newWorkspace` (:26). OQ-9 writes the hint "Send it with ⌃⌥⌘⇧n" (docs/decisions/open-questions.md:49), which can read as the N key; the owner chose "Send it with ⌃⌥⌘⇧1–9", as the spec's story 9 and release gate item 5 now say.
- A workspace whose policy is forget never holds a member without a window (Issue 01), so its rows have no enabled ✕.
- Under show and reopen, a window moved to another display becomes a missing member while its app runs (Issue 06, D6). Once Issue 06 has landed, the model shows it as missing with an enabled ✕, and the ✕ forgets it.
- A launch claim (Issue 04) names its member, under Issue 10's invariant: a claim with no window names a missing member, and a claim with a window names the member that holds it. If Issue 04 has landed when this runs (the ledger runs 04 before 13), `memberRemoved` also ends that member's claim, with a test. Otherwise Issue 14, which runs after both, builds it.
- MVP 04 Issue 03 (`.scratch/archive/mvp-04-edit-and-share/issues/03-shared-windows.md`) adds "Share" to this "+" menu and changes this ✕; its "Also needs" line cites "#05 ('+' and ✕)", which after the split means this Issue. That line is outside this Issue's files. The "+" entry shape should leave room for a second action per window.
- Adding an `Event` case breaks the exhaustive switches in Tests/KokoCoreTests/RandomSequenceTests.swift (:107-183 and :267-298); add the case there and change no count or assertion. Any other existing test that fails: stop and ask.
- **Test first** in KokoCore (SW-23): the model from fake states, and `memberRemoved` with invariants after each step. Run them and see them fail.
- The owner checks the "+" and the ✕ on screen through the release gate (SW-24).

Decided by the owner (2026-11-20, Comments):

- **Where:** rows in the build-mode panel, one per zone with its "+" and its members, each with an ✕. The zone overlay stays click-through, so dragging a window into a zone in build mode is untouched. The other way was a clickable panel per zone on screen (UX-11's wording).
- **Members with a free placement** are listed in a separate "Free" row, each with its ✕ (the main session's reading, not asked; the owner can overrule).
- **Search:** the "+" list is a searchable popover, a key panel. It is the surface Issue 14's apps join. The other way was an `NSMenu` with no search field.
- **Which windows:** windows already in this workspace and left-alone windows are listed too, next to the windows of other workspaces.
- **Order:** grouped by workspace, in workspace-number order.
- **The hint:** "Send it with ⌃⌥⌘⇧1–9".

**Rules:** SW-13, SW-14, SW-17, SW-20, SW-23, SW-24, SW-29, SW-40, SW-43; ADR-0002.

- [ ] Model tests: in build mode, each zone of the active workspace lists its members with app name and title, in layout order numbered from 1; a missing member shows as missing with an enabled ✕; a member with a window shows a disabled ✕ with the hint "Send it with ⌃⌥⌘⇧1–9"; an app with no name shows its bundle id.
- [ ] Model tests: each zone's "+" entries are every tracked window, those of other workspaces, those of this workspace and left-alone ones, grouped by workspace in workspace-number order with unnumbered workspaces last and, within a workspace, by app name then title; each has app name, title and the place event for that window, the active workspace and that zone.
- [ ] A model test: outside build mode, and while the name prompt is open, there is no model.
- [ ] Reducer tests: `memberRemoved` for a missing member removes it, its placements in every configuration, its `lastFocused` and its focus-history entry; for a member with a window, an unknown workspace and an unknown member, nothing changes and no effect is returned (one `@Test(arguments:)` table).
- [ ] A model test: members with a free placement are listed in the "Free" row, in member-id order, each with its ✕ (enabled when missing, disabled with the hint otherwise), and that row has no "+" entries.
- [ ] Only if Issue 04 has landed: a reducer test that `memberRemoved` on a missing member with a claim removes the member and its claim, and the invariants hold.
- [ ] The typecheck check and the full suite pass, with RandomSequenceTests.swift changed only in its exhaustive switches.

## Comments

- 2026-11-19, triage: the owner chose the full split (D8). This Issue is the "+" with running windows, the ✕ and `memberRemoved`; the place event is Issue 05 and the "+" with an app is Issue 14.
- 2026-11-19, triage: a window moved to another display becomes a missing member under show and reopen only (D6), so the ✕ can meet a missing member whose app is running.
- 2026-11-20, owner: "+" and ✕ are rows in the build-mode panel: one row per zone with its "+" and its members, each with an ✕.
- 2026-11-20, triage: members with a free placement are listed in a separate "Free" row, each with its ✕ (conventional reading, not asked; the owner can overrule).
- 2026-11-20, owner: the "+" list is a searchable popover (a key panel, as the name prompt does).
- 2026-11-20, owner: it lists windows already in this workspace (a second way to change a window's zone) and left-alone windows (they get the zone and move there when they come back).
- 2026-11-20, owner: windows are grouped by their workspace, in workspace-number order.
- 2026-11-20, owner: the hint text is "Send it with ⌃⌥⌘⇧1–9".

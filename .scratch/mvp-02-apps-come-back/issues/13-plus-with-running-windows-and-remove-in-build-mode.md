# 13: "+" with running windows, and ✕, in build mode

**What to build:** in build mode each zone of the active workspace gets a "+" that lists running windows (UX-12, story 7); picking one sends Issue 05's place event for that window, the active workspace and that zone (UX-13, story 8). Each member gets an ✕ (UX-14, OQ-9, story 9): on a missing member it forgets the member; on a member with a window, whose only workspace is this one (always the case before MVP 04), it is disabled, with a hint to send the window instead, so no window is ever stranded or made unmanaged. Apps in the "+" list are Issue 14.

- **A pure model** in KokoCore, built from the state and an injected `(BundleID) -> String?` for app names, as `BarSnapshot(state:pid:appName:)` takes it, with the bundle id standing in for a missing name. Nil outside build mode and while the name prompt is open, as `BuildModePanelModel`. Per zone of the active workspace on the main display, current configuration, in layout order and numbered from 1 as `ZoneOverlayModel.numbers`:
  - its members, in member-id order, each with its app name, its title (the tracked window's `fingerprint.title`; for a missing member, its fingerprint snapshot's title), whether it is missing, and its ✕: enabled for a missing member, disabled with the hint for a member with a window;
  - its "+" entries: the running windows chosen by the owner (below), each with app name and title, and the place event it sends.
- It is a new model, not a wider `BuildModePanelModel` or `ZoneOverlayModel`, so neither's init nor tests change: BuildModePanelModelTests calls `BuildModePanelModel(state)` throughout, and ZoneOverlayModelTests compares whole values (Tests/KokoCoreTests/ZoneOverlayModelTests.swift:40, :60-61).
- **The ✕ event**: `memberRemoved(WorkspaceID, MemberID)` (the spec's name). A missing member leaves the workspace with its placements in every configuration, stops being the workspace's `lastFocused`, and leaves the focus history, as `forgetWindow` does for a member with a window. Whatever Issue 06 keeps on such a member (its last live binding) goes with it. A member with a window, an unknown workspace or an unknown member changes nothing (OQ-9; MVP 04 Issue 03 makes the ✕ unshare a shared window).
- **The UI**, verified by hand (SW-24): the "+" and ✕ where the owner chooses (below), each acting only while koko is trusted, as the panel's Delete does.

**Files:** Sources/KokoCore/BuildMode/BuildModeZonesModel.swift, Sources/KokoCore/Events/Event.swift, Sources/KokoCore/Workspace/WorkspaceState+Handle.swift, Sources/KokoCore/Workspace/WorkspaceState+MemberRemoved.swift, Sources/KokoSpaces/BuildModePanelView.swift, Sources/KokoPlatform/ZoneOverlay/, Sources/KokoSpaces/KokoSpacesApp.swift, Tests/KokoCoreTests/BuildModeZonesModelTests.swift, Tests/KokoCoreTests/MemberRemovedTests.swift, Tests/KokoCoreTests/RandomSequenceTests.swift

**Files, in detail:** Sources/KokoCore/BuildMode/BuildModeZonesModel.swift (new), Sources/KokoCore/Events/Event.swift, Sources/KokoCore/Workspace/WorkspaceState+Handle.swift, Sources/KokoCore/Workspace/WorkspaceState+MemberRemoved.swift (new), Sources/KokoSpaces/BuildModePanelView.swift or a new clickable panel in Sources/KokoPlatform/ZoneOverlay/ (per the owner's answer on where they are drawn), Sources/KokoSpaces/KokoSpacesApp.swift (the app-name closure), Tests/KokoCoreTests/BuildModeZonesModelTests.swift (new), Tests/KokoCoreTests/MemberRemovedTests.swift (new), Tests/KokoCoreTests/RandomSequenceTests.swift (exhaustive switches only)

**Blocked by:** 01, 05

**Status:** needs-info

**Notes:**

- Why 01: the enabled ✕ acts on a missing member, which Issue 01 creates. Why 05: a picked window is placed by its event. Not 04: nothing here launches. Issue 01 also adds the closed-app policy picker to the build-mode panel and its model, so this Issue runs after it, never beside it.
- What exists at 010992d:
  - `BuildModePanelModel` (Sources/KokoCore/BuildMode/BuildModePanelModel.swift:5-33) holds the name, number, display, templates, `current` and `canDelete`; no zones, members or app names. Nil outside build mode and while the name prompt is open (:21-23).
  - The panel view (Sources/KokoSpaces/BuildModePanelView.swift:17-59): the name field, the template buttons (:33-45), Delete with a trust check (:47-49), Done (:51). The panel is a non-activating `NSPanel` (Sources/KokoSpaces/BuildModePanelController.swift:50-65), one level above the screen saver (:57), key only when a control needs typing (:59).
  - The zone overlay draws each zone with only its number, at the `.screenSaver` level, and is click-through (`panel.ignoresMouseEvents = true`, Sources/KokoPlatform/ZoneOverlay/ZoneOverlay.swift:32-33). Nothing shows members, and nothing shows missing members, in build mode.
  - App names: `KokoSpacesApp.appName(of:)` (Sources/KokoSpaces/KokoSpacesApp.swift:93-105) is passed to the Engine (:62); `Engine.appName` is internal (Sources/KokoPlatform/Engine/Engine.swift:45). The view gets the closure from the composition root, or the Engine exposes it.
  - The state knows only tracked windows (`WorkspaceState.windows`); a window on another display or not managed cannot be listed without a new observation.
  - `forgetWindow` (Sources/KokoCore/Workspace/WorkspaceState+Membership.swift:27-39) is the cleanup `memberRemoved` mirrors for a member with no window.
  - The hint: ⌃⌥⌘⇧ and a digit is `sendFrontWindow` (Sources/KokoCore/Hotkeys/HotkeyBinding.swift:21-24), and ⌃⌥⌘N is `newWorkspace` (:26). OQ-9 writes the hint "Send it with ⌃⌥⌘⇧n" (docs/decisions/open-questions.md:49).
- Under show and reopen, a window moved to another display becomes a missing member while its app runs (Issue 06, D6). Once Issue 06 has landed, the model shows it as missing with an enabled ✕, and the ✕ forgets it.
- A launch claim (Issue 04) names its member, under Issue 10's invariant: a claim with no window names a missing member, and a claim with a window names the member that holds it. If Issue 04 has landed when this runs (the ledger runs 04 before 13), `memberRemoved` also ends that member's claim, with a test. Otherwise Issue 14, which runs after both, builds it.
- MVP 04 Issue 03 (`.scratch/mvp-04-edit-and-share/issues/03-shared-windows.md`) adds "Share" to this "+" menu and changes this ✕; its "Also needs" line cites "#05 ('+' and ✕)", which after the split means this Issue. That line is outside this Issue's files. The "+" entry shape should leave room for a second action per window.
- Adding an `Event` case breaks the exhaustive switches in Tests/KokoCoreTests/RandomSequenceTests.swift (:107-183 and :267-298); add the case there and change no count or assertion. Any other existing test that fails: stop and ask.
- **Test first** in KokoCore (SW-23): the model from fake states, and `memberRemoved` with invariants after each step. Run them and see them fail.
- The owner checks the "+" and the ✕ on screen through the release gate (SW-24).

Open for the owner (triage report Q5, Q7, Q9 (search), Q11, Q12; the owner's 2026-11-19 triage decisions do not answer them):

- **Does the "+" list windows already in this workspace?** (a) Yes: a second way to change a window's zone, next to dragging. (b) No: a shorter list. Either way Issue 05's event re-zones them (templates need it), and picking a window into the zone it is in changes nothing.
- **Which running windows, in what order?** Tracked windows of other workspaces only, or also left-alone ones (minimized, or their app hidden)? A left-alone window gets the zone but stays where it is until it comes back (Issue 05). Grouped by app, by workspace, or one flat list; sorted by app name, by workspace number, or by recent focus.
- **Search.** (a) An `NSMenu`: the cheapest, with no search field (its type-to-select behaviour is from memory, not checked). (b) A searchable popover: it needs a key window; SW-17 and the name prompt show that a non-activating panel can become key. The answer fixes the surface Issue 14's app entries join.
- **Where are the "+" and the ✕ drawn?** (a) On each zone on screen (UX-11): the overlay is click-through, so each button needs its own clickable panel, placed so that dragging a window into a zone in build mode still works; the most platform work, checked only by hand, and a short hand check that the buttons do not take a drag would be added. (b) A row per zone in the build-mode panel: simpler, but departs from UX-11's wording. For the ✕: on each window on screen, or in a list of members per zone; a missing member has no window to draw an ✕ on. Members with a free placement are in no zone: their ✕ is listed apart, or not offered.
- **The hint text.** "Send it with ⌃⌥⌘⇧n" written literally can read as the N key, and ⌃⌥⌘N creates a workspace. Options: keep it, "Send it with ⌃⌥⌘⇧1–9", or the digits of the other existing workspaces.

**Rules:** SW-13, SW-14, SW-17, SW-20, SW-23, SW-24, SW-29, SW-40, SW-43; ADR-0002.

- [ ] Model tests: in build mode, each zone of the active workspace lists its members with app name and title, in layout order numbered from 1; a missing member shows as missing with an enabled ✕; a member with a window shows a disabled ✕ with the hint text the owner chose; an app with no name shows its bundle id.
- [ ] Model tests: each zone's "+" entries are the windows the owner chose, in the chosen order, each with app name, title and the place event for that window, the active workspace and that zone.
- [ ] A model test: outside build mode, and while the name prompt is open, there is no model.
- [ ] Reducer tests: `memberRemoved` for a missing member removes it, its placements in every configuration, its `lastFocused` and its focus-history entry; for a member with a window, an unknown workspace and an unknown member, nothing changes and no effect is returned (one `@Test(arguments:)` table).
- [ ] A test for the owner's answer on members with a free placement.
- [ ] Only if Issue 04 has landed: a reducer test that `memberRemoved` on a missing member with a claim removes the member and its claim, and the invariants hold.
- [ ] The typecheck check and the full suite pass, with RandomSequenceTests.swift changed only in its exhaustive switches.

## Comments

- 2026-11-19, triage: the owner chose the full split (D8). This Issue is the "+" with running windows, the ✕ and `memberRemoved`; the place event is Issue 05 and the "+" with an app is Issue 14.
- 2026-11-19, triage: a window moved to another display becomes a missing member under show and reopen only (D6), so the ✕ can meet a missing member whose app is running.

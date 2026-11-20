# 05: Place a tracked window in a zone

**What to build:** one reducer event that puts a tracked window in a zone of a workspace: the place event. Three callers share it instead of each writing a copy: this feature's "+" picker (Issue 13), the template-with-apps apply (`.scratch/archive/mvp-02-templates-with-apps/issues/01-save-and-apply-a-template-with-apps.md`, which places a listed app's window that is already open in the workspace being set up) and the CLI's v3 `place` command (`.scratch/archive/cli-control/spec.md`, Implementation Decisions, v3). It has no UI.

- A new `Event` case naming the window (`WindowKey`), the workspace (`WorkspaceID`) and the zone (`ZoneID`). Working name `place(window:workspace:zone:)`. It takes a zone only; CLI v3 later widens it or adds a second event for a free frame. It is the spec's `zoneFilled(from:)` (spec, Implementation Decisions, "New effects"): the spec's events line is rewritten to the chosen name.
- A window that is a member of another workspace moves here by default (UX-13). The member keeps its member id, as in `sendFrontWindow` and the build-mode bring-in. The source workspace keeps nothing: the member and its placements in every configuration leave it, and its `lastFocused` is cleared, as `sendFrontWindow` does (WorkspaceState+Send.swift:36-40); the source zone is empty. Its placement in the target becomes `.zone(id:display:)` on the main display, for the current display configuration.
- A window that is already a member of the target workspace only changes its placement to the zone; its membership does not change. The template apply needs this.
- The target is the active workspace only. The window is restored to the zone's frame and its visibility becomes `.shown(frame:)`, as the snap does, and it is focused: one `focus` effect after the restore, with `focusedWindow` and the focus history following, as the bring-in does with `markFocused`. A left-alone window only gets the placement, with no restore and no focus, as `chooseTemplate` does.
- Nothing changes, and no effect is returned, when the window is not tracked, the workspace does not exist or is not the active one, the zone is not in the target's zone layout on the main display for the current configuration, or the window is already a member of the target placed in that zone. A "+" model built before a `chooseTemplate` (which mints new zone ids) then sends nothing harmful.
- **One membership helper.** The member moves through one helper, and the four hand-written moves are rewritten on it: `sendFrontWindow` (WorkspaceState+Send.swift:36-44), the build-mode bring-in (WorkspaceState+Activated.swift:89-96), `delete` (WorkspaceState+Delete.swift:32-42) and `cancelNewWorkspace` (WorkspaceState+Switch.swift:68-78), each with its free placements as today. Their tests pass unchanged.

**Files:** Sources/KokoCore/Events/Event.swift, Sources/KokoCore/Workspace/WorkspaceState+Handle.swift, Sources/KokoCore/Workspace/WorkspaceState+Place.swift, Tests/KokoCoreTests/PlaceTests.swift, Tests/KokoCoreTests/RandomSequenceTests.swift, Tests/KokoCoreTests/Support/RandomEvents.swift, GLOSSARY.md, .scratch/archive/mvp-02-apps-come-back/spec.md, Sources/KokoCore/Workspace/WorkspaceState+Send.swift, Sources/KokoCore/Workspace/WorkspaceState+Activated.swift, Sources/KokoCore/Workspace/WorkspaceState+Delete.swift, Sources/KokoCore/Workspace/WorkspaceState+Switch.swift

**Files, in detail:** Sources/KokoCore/Events/Event.swift, Sources/KokoCore/Workspace/WorkspaceState+Handle.swift, Sources/KokoCore/Workspace/WorkspaceState+Place.swift (new), Tests/KokoCoreTests/PlaceTests.swift (new), Tests/KokoCoreTests/RandomSequenceTests.swift (exhaustive switches only), Tests/KokoCoreTests/Support/RandomEvents.swift (only if the generator sends the event), GLOSSARY.md, .scratch/archive/mvp-02-apps-come-back/spec.md (the events line). The membership helper's four callers: Sources/KokoCore/Workspace/WorkspaceState+Send.swift, WorkspaceState+Activated.swift, WorkspaceState+Delete.swift, WorkspaceState+Switch.swift.

**Blocked by:** none

**Status:** ready-for-agent

**Notes:**

- Why no "Blocked by 01": the event works on MVP 01's model, where every member has a window. A missing member is never the window being placed.
- Why no "Blocked by 04": nothing here launches an app or reads a claim.
- Precedents (line numbers at 010992d):
  - `sendFrontWindow` (Sources/KokoCore/Workspace/WorkspaceState+Send.swift:23-49): the member leaves the source with its placements in every configuration (:36-39), the source's `lastFocused` is cleared (:40), the member joins the target with its id (:41-44); nothing is parked during show all (:45); the window is parked and the source's next member focused (:46-48).
  - The build-mode bring-in (Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:42-44, 83-101; OQ-2): the same move into the active workspace with a free placement, a restore, and `markFocused` plus `focusedWindow` (:97-100). The app is already active there, so no focus effect is returned.
  - The snap (Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:64-71): placement `.zone`, visibility `.shown(frame:)` at the zone's frame, one `restore`.
  - `chooseTemplate` (Sources/KokoCore/Workspace/WorkspaceState+BuildMode.swift:48, 53-60): the zone's frame from `ZoneGeometry.frame(for:in:)` on the display's visible frame; left-alone and non-shown windows get no restore.
  - `mainDisplayZones()` (Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:147-154) gives the active workspace's zones, the only target.
- Invariants that bear on it (Sources/KokoCore/Workspace/WorkspaceState+Invariants.swift): 2, one workspace per window (:21-37); 3, every member placed (:39-45); 4, the active workspace's members shown and every other window parked, left-alone windows exempt (:47-61); 5, nothing parked during show all.
- `handle(_:)` is an exhaustive switch (Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:11-63). Adding an `Event` case breaks the exhaustive switches in Tests/KokoCoreTests/RandomSequenceTests.swift (:107-183 and :267-298). Add the case there and change no count or assertion. Whether Support/RandomEvents.swift generates the event is this Issue's choice; if generating it makes any existing `> 0` count in RandomSequenceTests.swift (:187-221, :307) fail, stop and ask. Any other existing test that fails: stop and ask.
- GLOSSARY.md gains "Place" next to **Send** (GLOSSARY.md:43-45), which says "_Avoid_: move to (when membership is meant)".
- **Test first**, in KokoCore, asserting `(state, event) -> (state, effects)` inline with invariants after every step (SW-23). The refusals are one `@Test(arguments:)` table (SW-20). Prior art: SendTests, ActivatedTests (branch 3, the bring-in), BuildModeTests (`chooseTemplate`'s restores), DropTests (the snap). Run them and see them fail.

Decided by the owner (2026-11-20, Comments):

- **A zone only.** The other way was a `Placement` (zone or free frame), which CLI v3 could reuse as is.
- **The active workspace only.** "+" and the template apply both act on it; CLI story 7 ("a zone of a workspace, not only the front one", cli-control spec.md:23) extends the event later. The show-all question, which only a target that is not active raised, is moot.
- **The source workspace keeps nothing**, as with send and the bring-in. The other way was a missing member left in the source zone.
- **The placed window is focused**: the app activates, and the window comes to the front of its zone (a zone can hold several windows, UX-7). The other way was no `focus` effect.
- **One membership helper** instead of five copies (roadmap decision 12 left its timing to this triage).

**Rules:** SW-13, SW-20, SW-23, SW-29, SW-40, SW-43; ADR-0002.

- [ ] A reducer test: a window of another workspace placed in a zone of the active workspace leaves the source with its placements in every configuration, joins with that zone as its placement, keeps its member id, is restored to the zone's frame and becomes `.shown` there; the batch is exactly that restore, then one `focus` on the window, and `focusedWindow` is the window.
- [ ] A reducer test: a window already in the active workspace, free or in another zone, placed in a zone gets that zone as its placement, is restored there and focused, as above; its membership does not change.
- [ ] Reducer tests (one `@Test(arguments:)` table): an untracked window, an unknown workspace, a workspace that is not active, a zone not in the target's layout on the main display, and the zone the window is already placed in each change nothing and return no effect.
- [ ] A reducer test: a left-alone window gets the zone placement, with no restore and no focus.
- [ ] `sendFrontWindow`, the bring-in, `delete` and `cancelNewWorkspace` move members through the membership helper, and SendTests, ActivatedTests, DeleteTests and NewWorkspaceTests pass with no test file edited.
- [ ] GLOSSARY.md has the "Place" entry, and the spec's events line names the event.
- [ ] The typecheck check and the full suite pass.

## Comments

- 2026-11-19, triage: the owner chose the full split (D8). This number keeps the place event alone, in the core with no UI, because templates-with-apps and the CLI cite "#05's place event"; "+" with running windows and ✕ are Issue 13, "+" with an app is Issue 14.
- 2026-11-19, triage: MVP 01's release gate has passed (G), so this Issue has no "Also needs" line.
- 2026-11-20, owner: the event takes a zone only.
- 2026-11-20, owner: the target is the active workspace only (the show-all question is moot).
- 2026-11-20, owner: the source workspace keeps nothing: the member and its placements in every configuration leave. 05 stays blocked by none.
- 2026-11-20, owner: the placed window is focused (one `focus` effect after the restore).
- 2026-11-20, owner: yes, one membership helper; `sendFrontWindow`, the bring-in, `delete` and `cancelNewWorkspace` are rewritten on it, and their tests pass unchanged.

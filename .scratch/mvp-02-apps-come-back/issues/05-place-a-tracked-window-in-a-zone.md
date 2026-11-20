# 05: Place a tracked window in a zone

**What to build:** one reducer event that puts a tracked window in a zone of a workspace: the place event. Three callers share it instead of each writing a copy: this feature's "+" picker (Issue 13), the template-with-apps apply (`.scratch/mvp-02-templates-with-apps/issues/01-save-and-apply-a-template-with-apps.md`, which places a listed app's window that is already open in the workspace being set up) and the CLI's v3 `place` command (`.scratch/cli-control/spec.md`, Implementation Decisions, v3). It has no UI.

- A new `Event` case naming the window (`WindowKey`), the workspace (`WorkspaceID`) and the zone (`ZoneID`). Working name `place(window:workspace:zone:)`. It is the spec's `zoneFilled(from:)` (spec, Implementation Decisions, "New effects"): the spec's events line is rewritten to the chosen name.
- A window that is a member of another workspace moves here by default (UX-13). The member keeps its member id, as in `sendFrontWindow` and the build-mode bring-in. Its placement in the target becomes `.zone(id:display:)` on the main display, for the current display configuration.
- A window that is already a member of the target workspace only changes its placement to the zone; its membership does not change. The template apply needs this.
- When the target is the active workspace, the window is restored to the zone's frame and its visibility becomes `.shown(frame:)`, as the snap does. A left-alone window only gets the placement, with no restore, as `chooseTemplate` does.
- Nothing changes, and no effect is returned, when the window is not tracked, the workspace does not exist, the zone is not in the target's zone layout on the main display for the current configuration, or the window is already a member of the target placed in that zone. A "+" model built before a `chooseTemplate` (which mints new zone ids) then sends nothing harmful.
- The open questions below decide the rest: what the source workspace keeps, a target that is not active, show all, focus, and whether the four hand-written membership moves are rewritten on this event.

**Files:** Sources/KokoCore/Events/Event.swift, Sources/KokoCore/Workspace/WorkspaceState+Handle.swift, Sources/KokoCore/Workspace/WorkspaceState+Place.swift, Tests/KokoCoreTests/PlaceTests.swift, Tests/KokoCoreTests/RandomSequenceTests.swift, Tests/KokoCoreTests/Support/RandomEvents.swift, GLOSSARY.md, .scratch/mvp-02-apps-come-back/spec.md, Sources/KokoCore/Workspace/WorkspaceState+Send.swift, Sources/KokoCore/Workspace/WorkspaceState+Activated.swift, Sources/KokoCore/Workspace/WorkspaceState+Delete.swift, Sources/KokoCore/Workspace/WorkspaceState+Switch.swift

**Files, in detail:** Sources/KokoCore/Events/Event.swift, Sources/KokoCore/Workspace/WorkspaceState+Handle.swift, Sources/KokoCore/Workspace/WorkspaceState+Place.swift (new), Tests/KokoCoreTests/PlaceTests.swift (new), Tests/KokoCoreTests/RandomSequenceTests.swift (exhaustive switches only), Tests/KokoCoreTests/Support/RandomEvents.swift (only if the generator sends the event), GLOSSARY.md, .scratch/mvp-02-apps-come-back/spec.md (the events line). Only if the owner answers yes to the membership-helper question: Sources/KokoCore/Workspace/WorkspaceState+Send.swift, WorkspaceState+Activated.swift, WorkspaceState+Delete.swift, WorkspaceState+Switch.swift.

**Blocked by:** none

**Status:** needs-info

**Notes:**

- Why no "Blocked by 01": the event works on MVP 01's model, where every member has a window. A missing member is never the window being placed. This holds unless the owner picks option (b) of the source-workspace question, which creates a missing member and so needs Issue 01's invariant change.
- Why no "Blocked by 04": nothing here launches an app or reads a claim.
- Precedents (line numbers at 010992d):
  - `sendFrontWindow` (Sources/KokoCore/Workspace/WorkspaceState+Send.swift:23-49): the member leaves the source with its placements in every configuration (:36-39), the source's `lastFocused` is cleared (:40), the member joins the target with its id (:41-44); nothing is parked during show all (:45); the window is parked and the source's next member focused (:46-48).
  - The build-mode bring-in (Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:42-44, 83-101; OQ-2): the same move into the active workspace with a free placement, a restore, and `markFocused` plus `focusedWindow` (:97-100). The app is already active there, so no focus effect is returned.
  - The snap (Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:64-71): placement `.zone`, visibility `.shown(frame:)` at the zone's frame, one `restore`.
  - `chooseTemplate` (Sources/KokoCore/Workspace/WorkspaceState+BuildMode.swift:48, 53-60): the zone's frame from `ZoneGeometry.frame(for:in:)` on the display's visible frame; left-alone and non-shown windows get no restore.
  - `mainDisplayZones()` (Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:147-154) gives the active workspace's zones only; a non-active target needs the target's layout read directly.
- Invariants that bear on it (Sources/KokoCore/Workspace/WorkspaceState+Invariants.swift): 2, one workspace per window (:21-37); 3, every member placed (:39-45); 4, the active workspace's members shown and every other window parked, left-alone windows exempt (:47-61); 5, nothing parked during show all.
- `handle(_:)` is an exhaustive switch (Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:11-63). Adding an `Event` case breaks the exhaustive switches in Tests/KokoCoreTests/RandomSequenceTests.swift (:107-183 and :267-298). Add the case there and change no count or assertion. Whether Support/RandomEvents.swift generates the event is this Issue's choice; if generating it makes any existing `> 0` count in RandomSequenceTests.swift (:187-221, :307) fail, stop and ask. Any other existing test that fails: stop and ask.
- GLOSSARY.md gains "Place" next to **Send** (GLOSSARY.md:43-45), which says "_Avoid_: move to (when membership is meant)".
- **Test first**, in KokoCore, asserting `(state, event) -> (state, effects)` inline with invariants after every step (SW-23). The refusals are one `@Test(arguments:)` table (SW-20). Prior art: SendTests, ActivatedTests (branch 3, the bring-in), BuildModeTests (`chooseTemplate`'s restores), DropTests (the snap). Run them and see them fail.

Open for the owner (triage report Q2, Q3, Q4, Q6, Q13, Q14; the owner's 2026-11-19 triage decisions do not answer them):

- **Zone or `Placement`?** (a) A zone only: the smallest event, matching "+" and the template apply; CLI v3 later widens it or adds a second event for a free frame. (b) A `Placement` (zone or free frame): CLI v3 reuses it as is; more cases to test now, and a free frame must have its centre on a known display (invariant 6, WorkspaceState+Invariants.swift:63-78).
- **May the target be a workspace that is not active?** (a) Yes: the event then generalises send. A window shown in the active workspace and placed in another one is parked and the next member focused, as `sendFrontWindow` does; CLI story 7 ("a zone of a workspace, not only the front one", cli-control spec.md:23) needs this. More rules and tests now. (b) Active only: "+" and the template apply both act on the active workspace; the CLI extends the event later. D7 sets the rule for a new window that matches a missing member of a non-active workspace (it is parked), not for this event.
- **What does the source workspace keep?** (a) Nothing: the member and its placements in every configuration leave, as with send and the bring-in; the source zone is empty. (b) A missing member stays in the source zone, so the source still remembers "this app goes here". Its app is running, so it needs a rule like Issue 15's (kept out of the HUD and reopen while the app runs); two members of one app can make a later re-match ambiguous (Issues 09 and 03); and this Issue then needs Issue 01 (missing members) as a blocker.
- **Is the placed window focused?** (a) Yes: one `focus` effect after the restore; the app activates, and the window comes to the front of its zone (a zone can hold several windows, UX-7). `focusedWindow` and the focus history follow, as the bring-in does with `markFocused`. (b) No: no `focus` effect; the window may sit behind another member of the zone, and the user's focus stays where it was.
- **During show all**, if a non-active target is allowed: (a) nothing is parked or restored, as `sendFrontWindow` does (WorkspaceState+Send.swift:45), or (b) the window is restored to its zone. This matters only for the CLI: build mode ends show all (WorkspaceState+BuildMode.swift:17-19), and show all leaves build mode (WorkspaceState+ShowAll.swift:9-13).
- **Rewrite the four hand-written membership moves on this event?** `sendFrontWindow` (WorkspaceState+Send.swift:36-44), the bring-in (WorkspaceState+Activated.swift:89-96), `delete` (WorkspaceState+Delete.swift:32-42) and `cancelNewWorkspace` (WorkspaceState+Switch.swift:68-78) each move a member by hand, with free placements. (a) Yes: one membership helper instead of five copies; the change reaches four tested rules, whose tests must pass unchanged. (b) No: a smaller diff, and the copies stay. Roadmap decision 12 left "membership helper timing" to this triage. Until answered, they stay as they are.

**Rules:** SW-13, SW-20, SW-23, SW-29, SW-40, SW-43; ADR-0002.

- [ ] A reducer test: a window of another workspace placed in a zone of the active workspace leaves the source with its placements in every configuration, joins with that zone as its placement, keeps its member id, is restored to the zone's frame and becomes `.shown` there.
- [ ] A reducer test: a window already in the active workspace, free or in another zone, placed in a zone gets that zone as its placement and is restored there; its membership does not change.
- [ ] Reducer tests (one `@Test(arguments:)` table): an untracked window, an unknown workspace, a zone not in the target's layout on the main display, and the zone the window is already placed in each change nothing and return no effect.
- [ ] A reducer test: a left-alone window gets the zone placement and no restore.
- [ ] Reducer tests for the owner's answers: the event's shape, the source workspace, a non-active target and show all (if allowed), and focus.
- [ ] If the owner answers yes to the membership helper: the rewritten rules pass SendTests, ActivatedTests, DeleteTests and NewWorkspaceTests with no test file edited.
- [ ] GLOSSARY.md has the "Place" entry, and the spec's events line names the event.
- [ ] The typecheck check and the full suite pass.

## Comments

- 2026-11-19, triage: the owner chose the full split (D8). This number keeps the place event alone, in the core with no UI, because templates-with-apps and the CLI cite "#05's place event"; "+" with running windows and ✕ are Issue 13, "+" with an app is Issue 14.
- 2026-11-19, triage: MVP 01's release gate has passed (G), so this Issue has no "Also needs" line.

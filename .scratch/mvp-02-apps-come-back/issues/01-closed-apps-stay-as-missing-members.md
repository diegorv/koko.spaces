# 01: Closed apps stay in the workspace as missing apps

**What to build:** a workspace remembers "the Chrome goes here" after Chrome quits ([spec](../spec.md), stories 1-2). Each workspace's closed-app policy starts to act, and the build-mode panel sets it: show as missing (the default), reopen automatically, or forget. Reopening comes with the launch Issues (04, 10, 11); until then reopen behaves like show. Three parts:

- **A quit makes a missing member.** Under show and reopen, the member of a window whose app quit keeps its id, its app and its placements in every display configuration, gets the window's fingerprint (`Fingerprint(app:title:)`, the last non-empty title) as `Member.fingerprint`, and loses its window (`window = nil`, the one encoding of a missing app). It is no longer its workspace's `lastFocused` nor in `focusHistory`, as `forgetWindow` does today. The window record is dropped. Under forget, the member leaves as in MVP 01. Only a real app quit makes a missing member: a window closed while its app still runs leaves as in MVP 01, under every policy, and so does the last window of an app that keeps running (roadmap decision 5).
- **The rule follows the member.** "Every member points at a tracked window" becomes "every member with a window points at a tracked window" (invariant 2). A missing member still needs a placement in the current configuration (invariant 3), so a display change places it like any member; in a stored configuration that has no placement for it, it gets a free frame centred on the main display's visible frame, with the size of its frame in the outgoing configuration. Deleting a workspace, or cancelling a new one, drops its missing members with it.
- **The policy is set in build mode.** A new event sets a workspace's `closedAppPolicy`; the build-mode panel model gives the three policies and the selected one; the panel view shows them as one picker, all three from now on. Changing a workspace's policy to forget drops its missing members at once, with their placements in every configuration: a forget workspace never holds a member without a window. The field is already persisted, so a change is written like any other (`RuntimeStateChange.other`).

**Files:** Sources/KokoCore/Workspace/WorkspaceState+Membership.swift, Sources/KokoCore/Workspace/WorkspaceState+Observed.swift, Sources/KokoCore/Workspace/WorkspaceState+DisplayChange.swift, Sources/KokoCore/Workspace/WorkspaceState+Invariants.swift, Sources/KokoCore/Workspace/WorkspaceState+Delete.swift, Sources/KokoCore/Workspace/WorkspaceState+Switch.swift, Sources/KokoCore/Workspace/WorkspaceState+Handle.swift, Sources/KokoCore/Workspace/Invariant.swift, Sources/KokoCore/Workspace/Member.swift, Sources/KokoCore/Workspace/ClosedAppPolicy.swift, Sources/KokoCore/Events/Event.swift, Sources/KokoCore/BuildMode/BuildModePanelModel.swift, Sources/KokoSpaces/BuildModePanelView.swift, Tests/KokoCoreTests/ObservedTests.swift, Tests/KokoCoreTests/InvariantTests.swift, Tests/KokoCoreTests/DisplayChangeTests.swift, Tests/KokoCoreTests/RelaunchTests.swift, Tests/KokoCoreTests/DeleteTests.swift, Tests/KokoCoreTests/NewWorkspaceTests.swift, Tests/KokoCoreTests/BuildModePanelModelTests.swift, Tests/KokoCoreTests/RandomSequenceTests.swift, Tests/KokoCoreTests/Support/Fixtures.swift, GLOSSARY.md, .scratch/mvp-01-one-display/spec.md

**Files, in detail:**
- Sources/KokoCore/Workspace/WorkspaceState+Membership.swift
- Sources/KokoCore/Workspace/WorkspaceState+Observed.swift
- Sources/KokoCore/Workspace/WorkspaceState+DisplayChange.swift
- Sources/KokoCore/Workspace/WorkspaceState+Invariants.swift
- Sources/KokoCore/Workspace/WorkspaceState+Delete.swift (doc comment only)
- Sources/KokoCore/Workspace/WorkspaceState+Switch.swift (the `cancelNewWorkspace` doc comment only)
- Sources/KokoCore/Workspace/WorkspaceState+Handle.swift
- Sources/KokoCore/Workspace/Invariant.swift
- Sources/KokoCore/Workspace/Member.swift
- Sources/KokoCore/Workspace/ClosedAppPolicy.swift
- Sources/KokoCore/Events/Event.swift
- Sources/KokoCore/BuildMode/BuildModePanelModel.swift
- Sources/KokoSpaces/BuildModePanelView.swift
- Tests/KokoCoreTests/ObservedTests.swift
- Tests/KokoCoreTests/InvariantTests.swift
- Tests/KokoCoreTests/DisplayChangeTests.swift
- Tests/KokoCoreTests/RelaunchTests.swift
- Tests/KokoCoreTests/DeleteTests.swift
- Tests/KokoCoreTests/NewWorkspaceTests.swift
- Tests/KokoCoreTests/BuildModePanelModelTests.swift
- Tests/KokoCoreTests/RandomSequenceTests.swift (the exhaustive event switches only)
- Tests/KokoCoreTests/Support/Fixtures.swift (only for a helper that builds a state with a missing member; Issue 02 reuses it)
- GLOSSARY.md
- .scratch/mvp-01-one-display/spec.md, the `observed` row and invariant 2 (:265 and :283 at 010992d)

**Blocked by:** none

**Status:** ready-for-agent

**Notes:**

- **Test first**, reducer tests with the invariants after every step (SW-23), table-shaped where the policy is the only change (SW-20, `@Test(arguments: [ClosedAppPolicy])`). Run them and see them fail before the change.
- **Where the code changes, at 010992d:**
  - `forgetWindow` (`WorkspaceState+Membership.swift:27-39`) has three callers: `observe`'s apply step (`WorkspaceState+Observed.swift:169-172`), the drop on another display (`Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:59-62`) and relaunch (`WorkspaceState+Relaunch.swift:43-46`). Only the first changes here. The drop and `leftForAnotherDisplay` keep forgetting until Issue 06 (E15); relaunch keeps forgetting unmatched records until Issue 03. Issues 03 and 06 reuse the "become missing" mutator this Issue adds, so it takes a window key and keeps the member's id and placements; Issue 06 adds its marker (the window's last live binding) itself.
  - `Decision.leftForAnotherDisplay` (`Observed.swift:43-45`) is already apart from `Decision.gone` (`:40-42`), since mvp-01-hardening #04; `apply` unions them into `leaving` (`:169`). `gone` still mixes two cases (`:92-94`): CoreGraphics no longer lists the window id, or the pid is no longer in `observation.runningPIDs`. The second is "the app quit"; the first, with the pid running, is "closed while the app runs", which includes the app's last window. Tab swaps take only gone windows of running pids (`:130-143`) and are unchanged (ADR-0004).
  - `joinActiveWorkspace` sets `Member.fingerprint` to nil (`Membership.swift:16`); the fingerprint lives on the tracked window (`:14`, `TrackedWindow.fingerprint`), so it is copied before the record is dropped.
  - The display-change fill (`WorkspaceState+DisplayChange.swift:104-112`) gives a member that a stored arrangement does not place a free placement at its window's frame, and skips a member with no window (`:105`). A configuration not seen before (`:91-100`) already copies every placement of the outgoing one, missing members' included. In the stored case a missing member gets a free frame centred on the main display's visible frame, with the size of its frame in the outgoing configuration: the zone's frame for a zone placement, the stored frame for a free one (owner, (d)). Issue 02 restores a window that fills such a member to that frame. The other way was keeping the outgoing zone when the stored layout has its zone id.
  - Invariant 2 reports "member … has no window" (`WorkspaceState+Invariants.swift:25-28`); its doc is `Invariant.swift:6`. No existing InvariantTests test pins that report (`InvariantTests.swift:52` and `:64` cover a window in two workspaces and an untracked window), so the new wording gets a new test and those two stay unchanged.
  - Delete and cancel already drop a member with no window: `delete` skips it (`WorkspaceState+Delete.swift:33`) and then removes the workspace (`:43`); `cancelNewWorkspace` has the same skip (`WorkspaceState+Switch.swift:69`). No production change; tests pin it, and the doc comments that say "the workspace's members join its delete destination" (`Delete.swift:17-18`) and describe only windows for cancel (`Switch.swift:55-61`) say that missing members are dropped. The delete alert, "Its windows stay on screen and move to …" (`Sources/KokoSpaces/DeleteConfirmation.swift:16`), stays true.
  - Comments the change makes wrong: `ClosedAppPolicy.swift:1-2`, `Member.swift:6`, `Membership.swift:26`, the `observe` doc (`Observed.swift:4-9`), `Invariant.swift:6`, and GLOSSARY.md:162 ("In MVP 01 every workspace behaves as forget"). GLOSSARY.md:158 already states the rule.
  - Already safe with a missing member, read at 010992d: `assertDesk` (`WorkspaceState+Switch.swift:112-116` maps only members with a window), focus on a switch or send (`WorkspaceState+Send.swift:56-66` takes only shown members), send (`WorkspaceState+Send.swift:28`), `chooseTemplate` (`WorkspaceState+BuildMode.swift:47`, a zone placement follows the new template), `DebugWindowList.swift:37`, and the bar snapshot (`BarSnapshot.swift:70` lists only members with a window; Issue 07 changes that).
- **Known risk, accepted by the owner (Comments):** an observation reads the running apps first (`Sources/KokoPlatform/WindowSystem/LiveWindowSystem.swift:22`) and the CoreGraphics window list after an await (`:27`). An app that destroys its windows before its process exits sends `kAXUIElementDestroyedNotification` (`Sources/KokoPlatform/Accessibility/AccessibilityWatcher.swift:26`), which asks for a scan (`Sources/KokoPlatform/Observing/LiveObservationTriggers.swift:62-64`). A scan in that gap sees "window gone, app still running", so a real ⌘Q can forget a member instead of making it missing. Not checked on a real Mac. No quit grace is built here.
- **The policy event:** a new `Event` case beside `rename` (`Event.swift:35`), handled in `handle` (`WorkspaceState+Handle.swift:7-64`). The exhaustive switches in `RandomSequenceTests.swift:107` and `:267` gain the case (SW-40). The panel model (`BuildModePanelModel.swift:5-32`) gains the policy; the view sends the event at once, like the template buttons (`BuildModePanelView.swift:35-36`). The view is checked by hand at the release gate (SW-24).
- **Persisted already:** `Workspace.closedAppPolicy` is non-optional and defaults to `.showMissing` (`Workspace.swift:10`, `:15`); both workspace creation sites (`WorkspaceState+Switch.swift:43`, `WorkspaceState+Handle.swift:77`) take the default, and the codec writes it (`RuntimeStateCodecTests.swift:150`). `Member.fingerprint` is an optional `Codable` field already. No migration step (SW-35), and no new codec test.
- **Relaunch:** `relaunch` replaces the state with the persisted one (`Relaunch.swift:26`) and forgets only window records (`:43-46`), so a missing member survives a relaunch in the same or another boot session. `RandomSequenceTests.swift:137` (`kept == 0`) counts window records, not members, and stays as it is.
- **Spec rows:** MVP 01's `observed` row says "a gone window leaves every workspace" (`.scratch/mvp-01-one-display/spec.md:265`) and invariant 2 is stated in its MVP 01 form (`:283`). Both gain the MVP 02 rule, as Issue 03 rewrites that spec's `launched` rows. Issue 02 later edits the same `observed` row for the fill.
- **Existing test that pins the old behaviour:** `ObservedTests.swift:137` `a window whose app terminated leaves its workspace even while CoreGraphics still lists it` runs under the default policy, so its member now stays missing. Approved update (owner, Comments): add the forget policy to its state and keep every check, and add the show and reopen rows as a new test. Any other existing test that fails: stop and ask.
- **A change of policy to forget** (owner, (e)): the policy event drops every missing member of that workspace at once, with its placements in every configuration; members with a window stay. A missing member is never `lastFocused` nor in `focusHistory` (it lost them with its window), so nothing else changes. Issues 04, 07 and 13 rely on it: a forget workspace never holds a member without a window. The other way was applying forget only to later quits.
- **The status menu count** (owner, (f)): the menu titles each workspace "Name · N windows" from `members.count` (`Sources/KokoCore/StatusMenu/StatusMenuModel.swift:171`), so a missing member counts. No change to StatusMenuModel.
- **The picker** (owner, (g)): it offers show as missing, reopen automatically and forget now (spec story 2). Until Issues 04, 10 and 11 land, reopen behaves like show. The other way was offering reopen only once the launch Issues land.
- **Not here:** the bar snapshot's `missing` flag (Issue 07), the move-to-another-display rule (Issue 06), filling a waiting zone (Issue 02), the HUD and launches (Issues 04, 10-12), "+" and ✕ (Issues 13, 14). This Issue adds no park or restore effect.

**Rules:** SW-20, SW-23, SW-24, SW-29, SW-35, SW-38, SW-40; ADR-0002, ADR-0004, ADR-0005.

- [ ] The tests fail first, then pass.
- [ ] Reducer tests, one row per policy: when a window's app quits, under show and reopen its member stays with its id, its placements in every configuration, the window's fingerprint and no window, its window record is dropped, and it is neither `lastFocused` nor in `focusHistory`; under forget it leaves.
- [ ] Reducer tests, one row per policy: a window closed while its app still runs leaves; closing the last tracked window of an app that keeps running also leaves.
- [ ] A reducer test: an app with two windows in one workspace quits, under show; both members stay missing.
- [ ] Reducer tests: a window dropped with the cursor on another display, and one observed centred on another display, still leave under show (Issue 06 changes this).
- [ ] An InvariantTests test: a member with no window and a placement breaks no invariant; the same member with no placement for the current configuration breaks invariant 3.
- [ ] A reducer test: with a missing member, a display change into a stored configuration with no placement for it, and one into a configuration not seen before, keep invariants 2, 3 and 6; in the stored one the missing member gets a free frame centred on the main display's visible frame, with the size of its frame in the outgoing configuration.
- [ ] A reducer test: a missing member survives a relaunch, in the same boot session and in another.
- [ ] Reducer tests: deleting a workspace with one member with a window and one missing member gives the destination only the first, with effects only for windows; `cancelNewWorkspace` with a missing member in the new workspace does the same with `previous`. The doc comments at `WorkspaceState+Delete.swift:17-18` and `WorkspaceState+Switch.swift:55-61` say missing members are dropped.
- [ ] Reducer and panel-model tests: the policy event sets the active workspace's policy, the state change is `.other`, and `BuildModePanelModel` gives all three policies, with show as missing selected for a new workspace.
- [ ] A reducer test: setting a workspace's policy to forget while it holds two missing members and one member with a window drops both missing members with their placements in every configuration, keeps the other member, returns no effect, and the state change is `.other`; setting show or reopen keeps every member.
- [ ] `ObservedTests.swift:137` is updated only as the owner approved (the forget policy in its state, every check kept; the show and reopen rows in a new test); every other existing test passes unchanged, the random sequences included.
- [ ] The typecheck check and the full suite pass.

## Comments

- 2026-11-19, triage: MVP 01's release gate has passed (the owner worked through the list), mvp-01-hardening #01-#04 are done (a260e02, 20855ce, 8be65f3, e430515), and plan Q6 is moot since #04 ran. The "Also needs (other feature)" line is met and dropped.
- 2026-11-19, triage: only a real app quit makes a missing member. Closing the last window of an app that keeps running forgets its member, as closing any other window does (roadmap decision 5, read literally); a test pins it. The ~2 s quit grace is not built; it is built only if a probe on the Mac shows that a real ⌘Q can be seen as "window gone, app still running". The probe is not part of any Issue.
- 2026-11-19, triage: deleting a workspace drops its missing members with it, and `cancelNewWorkspace` follows the same rule. The code already skips members with no window; a test pins it and the doc comments are fixed.
- 2026-11-19, triage: the bar snapshot's `missing` flag, its bar-bridge Contract change and the check of the bar's reader move to Issue 07 (full split into 15 Issues; the original numbers keep what other features cite).
- 2026-11-20, owner: (d) a missing member gets, on a display change into a stored configuration with no placement for it, a free frame centred on the main display's visible frame, sized from the outgoing placement. This is also where Issue 02 later puts a window that fills it.
- 2026-11-20, owner: (e) changing a workspace's policy to forget drops its missing members at once. A forget workspace never holds a member without a window.
- 2026-11-20, owner: (f) the status menu count stays as it is: a missing member counts (`members.count`). No change to StatusMenuModel.
- 2026-11-20, owner: (g) the picker offers all three policies now; reopen behaves like show until Issues 04, 10 and 11 land.
- 2026-11-20, owner: approved the `ObservedTests.swift:137` update as proposed (the forget policy in its state, every check kept, the show and reopen rows added as a new test).

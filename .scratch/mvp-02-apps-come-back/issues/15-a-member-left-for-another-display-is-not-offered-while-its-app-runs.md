# 15: A member left for another display is not offered or launched while its app runs

**What to build:** a missing member that Issue 06 made from a window that left for another display is kept out of the missing-apps HUD and out of reopen launches while its app runs (roadmap decision 6a). Once its app no longer runs, it is offered or launched like any missing member. Reading taken: "relaunch" in decision 6a means the launches of the reopen policy, as the spec says, not koko's own relaunch.

- **Telling these members apart.** Issue 06's marker (the window's last live binding, on `Member`) is held only by such a member.
- **Knowing whether the app runs.** `WorkspaceState` keeps no running apps. Only an `Observation` carries `apps` and `runningPIDs`, and a switch carries no observation. So `observe` keeps the answer in the state: once the app no longer runs, it clears the marker, and from then on the member is an ordinary missing member. What "the app runs" means is open (see Notes). The criteria below are written to "the marker's own process", reading (a), and are rewritten to the answer.
- **The planner skips them.** Issue 04's planner skips a member that holds a marker. That covers the HUD offer under show, the `launch` effects and claims under reopen, and the event the Open click sends, which the reducer re-checks (owner, 2026-11-19). Write this against the planner as Issue 04 builds it.

**Files:** Sources/KokoCore/Workspace/WorkspaceState+Launch.swift, Sources/KokoCore/Workspace/WorkspaceState+Observed.swift, Sources/KokoCore/Workspace/Member.swift, Tests/KokoCoreTests/LaunchPlannerTests.swift, Tests/KokoCoreTests/ObservedTests.swift, Sources/KokoCore/Workspace/WorkspaceState.swift, Sources/KokoCore/BarSnapshot/BarSnapshot.swift, Tests/KokoCoreTests/BarSnapshotTests.swift

**Files, in detail:**
- Issue 04's planner file (Sources/KokoCore/Workspace/WorkspaceState+Launch.swift, if Issue 04 keeps that name)
- Sources/KokoCore/Workspace/WorkspaceState+Observed.swift
- Sources/KokoCore/Workspace/Member.swift (doc comment of the marker)
- Issue 04's planner tests (Tests/KokoCoreTests/LaunchPlannerTests.swift, if Issue 04 keeps that name)
- Tests/KokoCoreTests/ObservedTests.swift
- Under reading (b) only: Sources/KokoCore/Workspace/WorkspaceState.swift. Only if the bar leaves these members out: Sources/KokoCore/BarSnapshot/BarSnapshot.swift and Tests/KokoCoreTests/BarSnapshotTests.swift

**Blocked by:** 04, 06

**Status:** needs-info

**Notes:**

- **Why needs-info:** the three questions under "Open for the owner" change the criteria. Once they are answered and written here, this Issue is ready-for-agent.
- **Test first**, reducer tests with the invariants after every step (SW-23). Run them and see them fail before the change.
- **Checked at 010992d.**
  - The state has no running-app field (WorkspaceState.swift).
  - `Observation` has `apps` and `runningPIDs` (Sources/KokoCore/Events/Observation.swift:8-9).
  - Each `ObservedApp` carries its bundle id, pid and process start (Sources/KokoCore/Events/ObservedApp.swift:3-6).
  - A tracked window is gone when its pid is not in `runningPIDs` (WorkspaceState+Observed.swift:92-94).
  - Relaunch keeps a binding live only when the observed app with that pid has a process start within `processStartTolerance` (WorkspaceState+Relaunch.swift:4, :37-42).

  Under (a) the marker is cleared on the same test. The pid is gone from `runningPIDs`, or the app with that pid has a process start beyond the tolerance.
- **Relaunch.** Relaunch replaces the state with the persisted one and then calls `observe` (WorkspaceState+Relaunch.swift:26, :50). Under (a), a marker whose process is gone, and every marker after a reboot, is cleared there, with no change to relaunch.
- **The gap.** Between Issue 04's merge and this one's, entering a workspace with such a member offers an app whose window is on screen under show. Under reopen, it launches a running app with a claim. Under reopen, Issue 10 would then fill that claim with the app's next new window. No release falls in this gap, since MVP 02 ships at its release gate.
- **Open for the owner:** what "while its app runs" means.
  - (a) The same process, the marker's pid and process start. After a quit and a reopen, the member is ordinary, so Issue 02 can fill it and Issue 04 can offer or launch it. It needs no new state.
  - (b) Any process of that bundle id. The member stays excluded until no process of the app runs. The state must learn which bundle ids run, for example a field set from each observation, since a switch carries none. The marker is then cleared when no process of its bundle id runs. If Issue 04's Q-G is also answered (b), the two describe the same running-apps state: the first of Issues 04 and 15 to run builds that field and the other reuses it.
- **Open for the owner:** a window closed on the other display while its app runs.
  - (a) Accept that koko cannot see it. The member lingers, kept out of the HUD and reopen, until its app no longer runs. Then it is offered or launched. It needs no code.
  - (b) Detect it through the marker. When the marker's process runs but CoreGraphics no longer lists its window id (`Observation.windowList`), `observe` forgets the member, as roadmap decision 5 forgets a window closed while its app runs. A native-tab swap on the other display changes the window id (ADR-0004), so it reads as a close too.
- **Open for the owner:** whether the bar snapshot's `missing` flag (Issue 07) counts such a member while its app runs. Decision 6a names only the HUD and relaunch.
  - (a) It counts. The bar shows the app as missing in that workspace while its window is open on the other display. Nothing to build here.
  - (b) It does not count. Issue 07's rule (`missing` is true when every member of that app in the workspace has no window) gains an exception for a member that holds a marker. That is built here, and this Issue is then also blocked by 07.

**Rules:** SW-23, SW-29.

- [ ] Reducer tests: entering a workspace whose only missing member holds a marker, while its app runs, returns the switch's effects alone, with no offer under show and no `launch` effect or claim under reopen. With an ordinary missing member next to it, only the ordinary one is offered or launched.
- [ ] Reducer test: the Open click's event for that workspace plans no launch for that member while its app runs.
- [ ] Reducer test: an observation in which the marker's process no longer runs clears the marker. Entering the workspace then offers the member under show and launches it under reopen. (Rewritten to the answer on what "its app runs" means.)
- [ ] Reducer test: a relaunch in another boot session leaves no marker.
- [ ] Reducer test for the answer on a window closed on the other display, and, if the bar leaves these members out, a BarSnapshotTests row for it.
- [ ] Invariants hold after every step; the typecheck check and the full suite pass.

## Comments

- 2026-11-19, triage: the owner split the old Issue 06 in two. Issue 06 makes the member and keeps a marker, the window's last live binding. This Issue, blocked by 04 and 06, keeps such members out of the HUD and reopen while their app runs.
- 2026-11-19, triage: the owner decided the rule applies only under show and reopen. Under forget Issue 06 makes no such member (whether one made before a switch to forget stays is Issue 01's question (e)), so nothing here reads the policy.
- 2026-11-19, triage: the owner decided that a switch's batch may carry one HUD offer, and that a click on Open sends an event the reducer re-checks. The skip applies to that re-check too.

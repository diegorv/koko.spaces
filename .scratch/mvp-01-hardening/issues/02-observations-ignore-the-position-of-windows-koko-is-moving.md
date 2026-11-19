# 02: Observations ignore the position of windows koko is still moving

**What to build:** a scan can read a window after koko asked to move it and before the move landed, because a lane carries out one move at a time (Sources/KokoPlatform/Engine/EffectDispatcher.swift:150-157). Today the core trusts that read:
- A shown window centred on the main display has the stale frame adopted (WorkspaceState+Observed.swift:195-196). This needs a restore of a window that was already shown, to a new frame: a drop onto a zone (Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:62-68), a template change in build mode (WorkspaceState+BuildMode.swift:52-60), or the re-assert after a display change. A switch restores from the park point, whose window centre is not on the main display, so it adopts no frame. Send, cancelling a new workspace and delete can then copy the stale frame into a placement (WorkspaceState+Send.swift:29, 43-44; WorkspaceState+Switch.swift:70-77; WorkspaceState+Delete.swift:34-41).
- A shown window centred on another display is forgotten (:199-200). This can happen during a switch, when a display covers the area beyond the main display's bottom-right corner. It also happens after a display change, when the re-assert has marked members shown and sent their restores while the windows still sit at the old main display's park point (WorkspaceState+DisplayChange.swift:141-145). Issue 01 covers only the current park point.

The Engine should tell the core which windows are still being moved. For those windows, `refresh` updates title and left-alone state, but neither adopts the frame nor lets the window leave.

**Files:** Sources/KokoCore/Events/Observation.swift, Sources/KokoCore/Workspace/WorkspaceState+Observed.swift, Sources/KokoPlatform/Engine/Engine.swift, Sources/KokoPlatform/Engine/EffectDispatcher.swift, Tests/KokoCoreTests/ObservedTests.swift, Tests/KokoPlatformTests/EngineDispatchTests.swift, .scratch/mvp-01-one-display/spec.md

**Blocked by:** 01

**Status:** resolved

**Notes:**

- Found by reading at eaf4e93; not reproduced.
- "Still being moved" means a restore or park of the window current or pending in its lane (`Lane.hasMove`, EffectDispatcher.swift:33-35), or a landing at or after the observation's time (`landings`, :48, set at :156). These are the two facts the re-park guard already reads (:113-114).
- **Test first.** First add the defaulted `Observation` field and the empty dispatcher query, with nothing filling or reading them, so that the tests compile and fail on an assertion:
  - a reducer table test, for a shown window in the unsettled set, on `[Fixtures.mainDisplay, Fixtures.sideDisplay]`, with a settled observation:
    - (a) observed centred on the main display at an old frame: its recorded frame is unchanged;
    - (b) observed at `Frame(x: 2000, y: 200, width: 800, height: 500)`, centred on `Fixtures.sideDisplay` and far from the park point, so Issue 01's rule does not apply: it stays a member. Without the set, this is the existing test at ObservedTests.swift:177, which leaves. It stands in for the old main display's park point after a display change.
  - an Engine test for a move under way: a restore of a shown window to a new frame on the main display (for example a drop onto a zone) is held (`holdsCalls`, Tests/KokoPlatformTests/Support/FakeWindowSystem.swift:128-146) while a scan reads the window at its old frame. After the scan, the state still records the restore's frame.
  - an Engine test for a landing: an observation taken before such a restore landed is handled after it landed, as the existing test at EngineDispatchTests.swift:218 does for parks. The state still records the restore's frame.

  Run them and see them fail. If one passes before the fix, stop and report under Comments.
- **Fix**:
  - fill the field in `Engine.process` (Engine.swift:170-191) before `state.handle`, from the dispatcher query;
  - in `refresh`, a shown window in the set returns `.stays` without adopting its frame.

  Parked windows are unchanged, because the dispatcher's guards already drop re-parks of windows being moved. Keep both guards and the cap.
- In the spec's `observed` row (spec.md:264), add: "A window koko is still moving keeps its recorded frame and does not leave."
- Not covered: a failed restore counts as landed (:156), so a window left at its park point is settled. Issue 01 keeps it, and Issue 03 reports it.
- Known limit: a window of a slow app is ignored for position while its lane is busy.
- If an existing Engine test that inspects `observed` events through `didHandle` (Engine.swift:82, 173) fails because of the new field, stop and ask. Do not edit it without approval.

**Rules:** SW-12, SW-23, SW-43.

- [x] Failing tests show the stale frame adopted, through both a move under way and a landing, and the window forgotten today.
- [x] With the fix they pass; every existing test passes unchanged.
- [x] The spec's `observed` row states the rule.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-19, branch `issue/02-observations-ignore-the-position-of-windows-koko-is-moving`: a scan or observation of a window koko is still moving keeps its recorded frame and the window does not leave; the spec's `observed` row states the rule. Fix round added a test that a scan keeps the frame of a window whose restore waits in its lane. Tests: full suite passed at 0a18a85 (exit=0, 142 tests in 28 suites and 287 tests in 34 suites); typecheck, lint and EngineDispatchTests passed. Reviews: round 1 APPROVED, round 2 APPROVED.

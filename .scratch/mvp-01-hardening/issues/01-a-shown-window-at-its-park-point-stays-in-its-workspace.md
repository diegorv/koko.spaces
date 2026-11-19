# 01: A shown window seen at its park point stays in its workspace

**What to build:** a window koko has just restored, or failed to restore, can be read while it still sits at its park point. A display may cover the area beyond the main display's bottom-right corner, for example an external display to the right that reaches lower than the main display's bottom. Then the window's centre is on that display, and `refresh` treats it as having left. Its member, zone placement and focus history are forgotten, and it comes back, if at all, as a new window with a free placement. A window the state holds as shown and not left alone, whose top-left is at its own park point, should stay a member and keep its placement and recorded frame.

**Files:** Sources/KokoCore/Workspace/WorkspaceState+Observed.swift, Tests/KokoCoreTests/ObservedTests.swift, .scratch/mvp-01-one-display/spec.md

**Blocked by:** none

**Status:** resolved

**Notes:**

- Found by reading at eaf4e93; not reproduced. The pieces:
  - `.leaves` when the centre is on a non-main display: WorkspaceState+Observed.swift:199-200;
  - the forget at :103-105 drops the member, its placements and its focus history: WorkspaceState+Membership.swift:27-39;
  - the park point is the visible frame's maxX − 1, maxY − 1, or the corner itself for Zoom: Sources/KokoCore/Parking/ParkingGeometry.swift:25-31;
  - a switch sets visibility before its effects run: WorkspaceState+Switch.swift:127;
  - a failed restore is only logged (Sources/KokoPlatform/Engine/EffectDispatcher.swift:177-184) and still counts as landed (:156).
- **Test first**: one table test (SW-20), on `twoTerminalWindows(displays: [Fixtures.mainDisplay, Fixtures.sideDisplay])` (ObservedTests.swift:19). Each row is a settled observation of window 12. Window 12 (600 × 400) with its top-left at (1511, 981) has its centre at (1811, 1181), on `Fixtures.sideDisplay`. The rows:
  - Terminal at its park point, (1511, 981): it stays, with the same window key, member and placement, and visibility unchanged;
  - Zoom at the corner itself, (1512, 982): the same. `twoTerminalWindows` builds only Terminal windows, so this row builds its own state with `Fixtures.app(pid:bundleID:windows:)` and the bundle id `us.zoom.xos` (Tests/KokoCoreTests/Support/Fixtures.swift:21-28);
  - Terminal just outside the tolerance, centre still on `Fixtures.sideDisplay`: it leaves, as today;
  - Terminal at its park point but left alone (for example minimized): it leaves, as today.

  Run it and see the two park-point rows fail. If they pass at HEAD, stop and report under Comments: the trace is wrong, and nothing is changed.
- **Fix**: in `refresh`, after the main-display branch and before the `.leaves` line, return `.stays` when the window is not left alone and its observed top-left is within a named tolerance of `parkPosition(of:on:)` (WorkspaceState+Switch.swift:139-143). That path adopts no frame already. Put the comparison in one internal function, with the tolerance as a named constant, because Issue 03 reuses it. Pick a starting tolerance of a few points and record the value under Comments: it is a tuning value and a guess until Issue 05 measures it. Every other position keeps `.leaves`.
- In the spec's `observed` row (spec.md:264), after "a window now centred on another display leaves every workspace", add: "unless it is shown, not left alone, and sits at its own park point".
- The existing test at ObservedTests.swift:177 must pass unchanged.
- Not covered here:
  - a restore still in flight after a display change, which starts from the old park point (Issue 02);
  - a Dock change that moves the park point (`isSameConfiguration` ignores visible frames, WorkspaceState+Observed.swift:26-31).

**Rules:** SW-20, SW-23.

- [x] A failing reducer test shows the window forgotten.
- [x] With the fix it passes, the rows just outside the tolerance and left alone still leave, and every existing test passes unchanged.
- [x] The tolerance's value is recorded under Comments.
- [x] The spec's `observed` row states the exception.
- [x] The typecheck check and the full suite pass.

## Comments

- Tolerance: `WorkspaceState.parkPointTolerance` = 2 points on each axis (|dx| <= 2 and |dy| <= 2 from `parkPosition(of:on:)`), checked by `isAtParkPoint(_:topLeft:on:)` in WorkspaceState+Observed.swift. A guess until Issue 05 measures parked positions.
- The test's park-point rows failed at HEAD (window and workspaces changed), as traced; the other two rows passed.
- 2026-11-19, branch `issue/01-a-shown-window-at-its-park-point-stays-in-its-workspace`: a shown window observed within 2 points of its park point now stays in its workspace (`isAtParkPoint` in WorkspaceState+Observed.swift); spec's `observed` row states the exception; park-point table test also asserts no effects and Zoom's own park point. Tests: `swift build --build-tests` and `scripts/lint.sh` exit 0, ObservedTests 30 tests pass, full `swift test` at 463010e exit 0 with 0 failures. Reviews: round 1 APPROVED, round 2 APPROVED (re-review after the test fix).
- 2026-11-19, branch `issue/01-a-shown-window-at-its-park-point-stays-in-its-workspace`, deliver after the fix round: added the row "Terminal just below the tolerance" to ObservedTests.swift (covers the y-axis tolerance) and fixed the `observe` doc comment. Tests: full `swift test` at 4dd35b2 exit 0, 139 tests in 28 suites and 286 tests in 34 suites passed, 0 failures; `swift build --build-tests`, `scripts/lint.sh` and ObservedTests.swift exit 0. Reviews: round 1 APPROVED, round 2 APPROVED.

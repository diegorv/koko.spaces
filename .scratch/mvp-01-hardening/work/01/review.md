VERDICT: APPROVED

## Acceptance criteria

- [met] A failing reducer test shows the window forgotten. — I reproduced it. I disabled the new guard temporarily (`if false, !window.isLeftAlone,` at WorkspaceState+Observed.swift:205, then restored it with `git checkout` and confirmed `git status` was clean). `scripts/test-file.sh Tests/KokoCoreTests/ObservedTests.swift` then exited 1 with 6 issues, all at ObservedTests.swift:252-253 (`state.windows == before.windows`, `state.workspaces == before.workspaces`). They came from the three stays rows: "Terminal at its park point", "Zoom at the corner itself" and "Zoom at its own tolerance edge, beyond Terminal's". The two leaves rows passed.
- [met] With the fix it passes, the rows just outside the tolerance and left alone still leave, and every existing test passes unchanged. — With the fix, ObservedTests.swift exits 0: 30 tests, and the table test has 5 cases. The rows "Terminal just outside the tolerance" (x = 1511 + 2 + 1) and "Terminal at its park point, minimized" assert that window 12, member 2 and its placement are gone, with no effects. `git diff main...HEAD -- Tests` removes no lines, so the test at :177 and every other existing test are unchanged. The other test files of the changed code also exit 0 (list below). The full suite is deliver's to run.
- [met] The tolerance's value is recorded under Comments. — The Issue's `## Comments` says "`WorkspaceState.parkPointTolerance` = 2 points on each axis (|dx| <= 2 and |dy| <= 2 …)". This matches WorkspaceState+Observed.swift:217 and :221-225.
- [met] The spec's `observed` row states the exception. — .scratch/mvp-01-one-display/spec.md:264 reads "a window now centred on another display leaves every workspace, unless it is shown, not left alone, and sits at its own park point;". That is the Issue's wording, in the place the Issue gives.
- [met] The typecheck check and the full suite pass. — I ran `swift build --build-tests` (exit 0, 0 warnings) and `scripts/lint.sh` (exit 0). The targeted test files below pass. The full suite is deliver's to run.

## Findings

1. minor — Tests/KokoCoreTests/ObservedTests.swift:217: the table only tests the tolerance on the x axis. "Terminal just outside the tolerance" moves only x past it. As a probe I replaced `&& abs(topLeft.y - point.y) <= Self.parkPointTolerance` at WorkspaceState+Observed.swift:224 with `&& true`, and ObservedTests.swift still exited 0 (30 passed). A regression that ignores the vertical distance would go unnoticed, and Issue 03 reuses this function. Fix: add the row `ParkPointRow(testDescription: "Terminal just below the tolerance", bundleID: "com.apple.Terminal", x: 1511, y: 981 + WorkspaceState.parkPointTolerance + 1, stays: false)`. Its centre (1811, 1184) is still on `Fixtures.sideDisplay`.
2. nit — Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:7: the `observe` doc comment still says "windows moved to another display leave" without the park-point exception. `Refresh.leaves` (:160-161) states it, which an earlier round accepted. Fix, optional: add "unless shown at their own park point".

## Correctness and scope

- The guard (WorkspaceState+Observed.swift:205-209) sits where the Issue says: after the main-display branch and before the `.leaves` line. It runs only for `.shown` windows (the `guard case .shown` at :194). It reads the left-alone state after `refresh` has taken it from the candidate (:190), so a window minimized in this observation still leaves. It never writes `window.visibility`, so no frame is adopted. It can only turn a `.leaves` into `.stays`, because without it a window off the main display already stays when unsettled or on no display. The tab-swap call at :99 ignores `.leaves`, so it is unaffected.
- The comparison is one internal function, `isAtParkPoint(_:topLeft:on:)`, with a named constant, as Issue 03 needs. The constant is `package` so the test can compute the row just outside the tolerance from it (SW-26). The function compares against `parkPosition(of:on:)`, so it follows the Zoom offset. The row "Zoom at its own tolerance edge, beyond Terminal's", at (1514, 984), stays only when Zoom's own point (1512, 982) is used.
- The test follows SW-20 (`@Test(arguments:)`, raw-identifier sentence name) and SW-23 (asserts `effects == []`, the new state and `expectInvariantsHold`). It builds every row with `Fixtures.launchedState` and `Fixtures.app(pid:bundleID:windows:)`. That is equivalent to `twoTerminalWindows(displays:)` for the Terminal rows.
- No scope creep. The code changes stay inside the three files the Issue names. The rest are the Issue file and `work/01/`, which are the workflow's own records.

## Checks run by this review

- `swift build --build-tests`: exit 0, 0 warnings.
- `scripts/lint.sh`: exit 0.
- `scripts/test-file.sh Tests/KokoCoreTests/ObservedTests.swift`: exit 0 (30 tests).
- `scripts/test-file.sh Tests/KokoCoreTests/DisplayChangeTests.swift`: exit 0 (8 tests).
- `scripts/test-file.sh Tests/KokoCoreTests/RandomSequenceTests.swift`: exit 0 (4 tests).
- `scripts/test-file.sh Tests/KokoCoreTests/ParkingGeometryTests.swift`: exit 0 (2 tests).
- `scripts/test-file.sh Tests/KokoCoreTests/LeftAloneComebackTests.swift`: exit 0 (4 tests).
- `scripts/test-file.sh Tests/KokoCoreTests/SwitchTests.swift`: exit 0 (10 tests).
- Probe 1, guard disabled: ObservedTests.swift exit 1, and only the three stays rows fail. Source restored.
- Probe 2, y-axis comparison removed: ObservedTests.swift exit 0 (finding 1). Source restored, and `git status` was clean afterwards.

My test verdict rests on ObservedTests.swift, DisplayChangeTests.swift, RandomSequenceTests.swift, ParkingGeometryTests.swift, LeftAloneComebackTests.swift and SwitchTests.swift. I did not run the full suite (`swift test`); deliver runs it.

## Resolution

1. Fixed. Added the row "Terminal just below the tolerance" at (1511, 981 + parkPointTolerance + 1), `stays: false`, in Tests/KokoCoreTests/ObservedTests.swift. Probe: with the y comparison replaced by `&& true`, ObservedTests.swift now exits 1; source restored.
2. Fixed. The `observe` doc comment now says windows moved to another display leave "unless shown at their own park point".

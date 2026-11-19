# 03: A window left at its park point is reported

**What to build:** when a restore fails, or the app ignores it, the window stays at its park point while the state holds it as shown, and nothing says which window it is. A thrown failure gives one generic "effect not carried out" line (Sources/KokoPlatform/Engine/EffectDispatcher.swift:177-184). A move that Accessibility reports as done but the app ignores leaves no trace. After each observation, the Engine should report each window that the state holds as shown, that is not left alone, that is not still being moved (Issue 02), and whose observed top-left is at its own park point (Issue 01's park-point function and tolerance). The report goes through a callback that defaults to a log line. It moves nothing.

**Files:** Sources/KokoCore/Workspace/WorkspaceState+Observed.swift, Sources/KokoPlatform/Engine/Engine.swift, Tests/KokoCoreTests/ObservedTests.swift, Tests/KokoPlatformTests/EngineDispatchTests.swift

**Blocked by:** 01, 02

**Status:** resolved

**Notes:**

- Precedent: `reparkCapped`, a callback that defaults to a log line at `.notice` (EffectDispatcher.swift:49-64), logged under one category (SW-28). The default report logs at `.notice` too, so that Issue 05's `log stream --level info` shows it.
- A window that the same `observed` event restores is not reported: for example a parked member that a comeback's switch or the display re-assert restores in that event. The scan saw it before that restore. One way is to run the query on the state from before the event, which the Engine already keeps (`before`, Engine.swift:171).
- **Test first.** First add the callback, which nothing calls yet, and a query that returns no window, so that the tests compile and fail on an assertion:
  - a core table test (SW-20) of the query: a shown window at its park point, not left alone and not in the unsettled set, is reported. Each of these is not: left alone; in the unsettled set; away from the park point; parked before the event.
  - (1) an Engine test: the fake fails a restore (`failingCalls`), which leaves the window where it was parked (Tests/KokoPlatformTests/Support/FakeWindowSystem.swift:169-175). Advance the `FakeScheduler` (Tests/KokoPlatformTests/Support/FakeScheduler.swift:33) before the next scan: its clock starts at zero and moves only when advanced (:22), and a landing at or after the observation's time counts as still being moved. The next scan gives exactly one report, for that window. Do not change that comparison, here or in `dispatchReparks` (EffectDispatcher.swift:114).
  - (2) an Engine test: with the restore held (`holdsCalls`) during the scan, there is no report.

  Run them and see the core test's reported row and (1) fail. If they pass before the fix, stop and report under Comments.
- **Fix**: a pure query in the core over the observation, using Issue 01's park-point function and leaving out the unsettled windows and the windows the event restores. The Engine calls it after each `observed` event and passes each key to the callback. No effect and no state change.
- Known limits:
  - the report comes at the next scan, whatever triggers it, because nothing rescans after a failed move (Engine+Observing.swift:76-90);
  - a window that stays stuck is reported on every scan;
  - it is blind to an app that later moves the window elsewhere, and to a partial apply that leaves it off the point (Sources/KokoPlatform/Accessibility/AccessibilityElement.swift:56-64).
- This Issue reports and does not repair, by the owner's choice. Whether a repair follows is decided once reports are seen.

**Rules:** SW-20, SW-23, SW-28, SW-43.

- [x] A failing core test and a failing Engine test show no report today.
- [x] With the fix they pass; the held-restore test sees no report; every existing test passes unchanged.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-19, branch `issue/03-a-window-left-at-its-park-point-is-reported`: an observation now reports each shown window it sees at its park point (core report plus Engine wiring), with core and Engine tests; the review-1 fix added an Engine test that a parked window a comeback's switch restores is not reported. Full suite at 7b90c93: exit=0, 145 tests in 28 suites and 288 tests in 34 suites, none failed. Reviews: round 1 APPROVED, round 2 APPROVED (after a fix round).

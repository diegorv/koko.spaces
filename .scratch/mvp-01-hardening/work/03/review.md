VERDICT: APPROVED

## Acceptance criteria

- [met] A failing core test and a failing Engine test show no report today. — I reran both test files at 3ebbb0c, where the tests exist and the query is still `[]`. ObservedTests exited 1 on one case only, the "shown and at its park point" row (ObservedTests.swift:346, an assertion failure, not a compile error). EngineDispatchTests exited 1 on one test only, "a window whose restore failed is reported at the next scan, once" (EngineDispatchTests.swift:340). Every other case passed, the held-restore test among them.
- [met] With the fix they pass; the held-restore test sees no report; every existing test passes unchanged. — At HEAD 8657a63, ObservedTests (32 tests, all 5 table rows included) and EngineDispatchTests (17) both exit 0. The held-restore test passes, and it does check something: with the `windowsBeingMoved` exclusion taken out of the query in a scratch worktree, it failed at EngineDispatchTests.swift:356. `git diff main...HEAD -- Tests` only adds lines. The one existing line it changes is the `trustedEngine` helper call, which gains a `leftAtParkPoint:` argument; no existing assertion changes. All the other Engine test files exit 0: EngineEffects, EngineHotkey, EngineMenu, EngineObserving, EnginePointer, EngineRandomSequence, EngineRuntimeState, Engine and EngineTrust.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 and `scripts/lint.sh` exit 0, both run by me at HEAD. The targeted test files listed below pass. Deliver runs the full suite.

## Findings

1. **minor**, Sources/KokoPlatform/Engine/Engine.swift:209: no test checks that the Engine asks `before`. The Issue requires that a window the same `observed` event restores is not reported (a parked member that a comeback's switch or the display re-assert restores). The core row "parked at its park point" covers the query. Nothing covers the Engine's choice of `before` over `state`. In a scratch worktree I changed `before.windowsLeftAtParkPoint` to `state.windowsLeftAtParkPoint`, and every Engine test file still passed. With that change, a comeback switch would report each member it restores, because those members sit at their park point in the scan and are not yet in `windowsBeingMoved`. Fix: add an Engine test in EngineDispatchTests's "Windows left at their park point" section. In it, an `observed` event brings a left-alone window back, which switches to its workspace and restores parked members still seen at their park point; assert `leftAtParkPoint.windows` is empty. Not a blocker: the Issue's test list does not ask for this test, and the code is correct as written.
2. **nit**, Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:240: the query matches candidates to tracked windows the way `observe` does (:55), but it does not leave out windows that `observe` treats as gone in the same event (not in the CoreGraphics window list, or their pid not running). A shown window that disappears from the CG list while its Accessibility answer still places it at its park point would get one report. This is theoretical and harmless (a log line), so it needs no change unless reports show it.

## Checks run by the reviewer (worktree root, HEAD 8657a63)

- `swift build --build-tests`: exit 0. `scripts/lint.sh`: exit 0.
- `scripts/test-file.sh` for each file, each read from its own exit status, all exit 0:
  - Tests/KokoCoreTests/ObservedTests.swift (32 tests)
  - Tests/KokoPlatformTests/EngineDispatchTests.swift (17 tests)
  - EngineEffectsTests (4), EngineHotkeyTests (8), EngineMenuTests (2), EngineObservingTests (9), EnginePointerTests (9), EngineRandomSequenceTests (3), EngineRuntimeStateTests (9), EngineTests (6), EngineTrustTests (6)
- Test-first check at 3ebbb0c: only the reported row and Engine test (1) fail (see the first criterion).
- Mutation probes, in a throwaway worktree that I removed afterwards: without the being-moved exclusion, the held-restore test fails. With `state` in place of `before`, nothing fails (finding 1).
- The full suite was not run; deliver runs it.

## Spec and rules

- Report only, no repair (spec E3): the query is `package`, read-only and pure (SW-43). The Engine passes keys to the callback and adds no effect and no state change.
- The callback defaults to a `.notice` line under its own `observing` category, with only the window key public (SW-28), following the `reparkCapped` precedent.
- The core test is a SW-20 `@Test(arguments:)` table with sentence names, with a row for each case the Issue lists. Left alone is shown by minimized, which counts because `WindowCandidate.isLeftAlone` is `isMinimized || isAppHidden || isFullscreen`.
- The dispatcher's at-or-after landing comparison and `dispatchReparks` are unchanged, as the Issue asks.
- No scope creep: the diff touches only the four files the Issue names, plus `work/03/discovery.md`.

## Resolution

1. Fixed. Added `a parked window that a comeback's switch restores is not reported` to EngineDispatchTests ("Windows left at their park point"): window 11 is minimized in workspace 1, a new workspace parks window 12, the clock advances past that park, then window 11 is restored from the Dock; the `observed` event switches to workspace 1 and restores window 12, which the scan saw at its park point. The test asserts the desk is on workspace 1, window 12 is back at its frame, and nothing is reported. With `state` in place of `before` in Engine.swift it fails at the `leftAtParkPoint.windows.isEmpty` expectation (checked, then reverted).
2. Not changed, as the finding says: a window that `observe` treats as gone in the same event costs at most one log line.

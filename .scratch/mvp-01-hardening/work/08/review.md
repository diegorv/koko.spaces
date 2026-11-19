VERDICT: CHANGES_REQUESTED

Review of `git diff main...HEAD` (c814f00..7f78d41) on branch issue/08-e2e-tests-park-windows-the-way-macos-does.

## Acceptance criteria

- [met] With `parkLandsAbove` at a macOS-like default, a fast switch-away-and-back whose restore failed is reported at the next scan. — `FakeWindowSystem.parkLandsAbove` now defaults to 40 (Tests/KokoPlatformTests/Support/FakeWindowSystem.swift:54). EngineDispatchTests "a window whose restore failed is reported at the next scan, once" (EngineDispatchTests.swift:325) passes. In a probe worktree, with the landed-park fold in `Engine.process` disabled (Engine.swift:193), the same test fails at :340 (`leftAtParkPoint.windows == [terminal11Key]`), so the read-back is what makes it pass. A second probe test covered the faster case, where the park is still in flight when the switch back is handled. It passes on HEAD too, but the branch has no test for that case (finding 1).
- [met] Exact-frame asserts updated to the new default; no test weakened. — The only `-` lines under Tests/ are seven `windowSystem.frame(of:)` asserts in EngineDispatchTests.swift, changed from y 981 to y 941 (now lines 127, 128, 180, 222, 332, 374, 390). Each is the fake's frame of a parked window. The requested points in `calls` (`parkPoint`, y 981) are unchanged. Apart from those, the test diff only rewords doc comments and adds `.parkLanded` to two exhaustive switches. No `#expect` was removed or loosened. ObservedTests only gains rows and a helper.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0, `scripts/lint.sh` exit 0. Every targeted test file I ran passed (list below). The full suite is deliver's to run.

## Findings

1. **major**, Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:20-25 and Tests/KokoPlatformTests/EngineDispatchTests.swift:325: no test covers the branch where a landing is recorded "whatever the window's visibility". In the fastest real switch-away-and-back, the switch back is handled while the park is still in flight, so the landing is folded in after the window is already `.shown` again. In a probe worktree I changed the handler to record only when `.parked`. ObservedTests, EngineDispatchTests, EngineObservingTests, EngineRandomSequenceTests and RandomSequenceTests all still passed. So the tests can pass while the in-flight case, the real-Mac double-press case the Issue is about, is broken. Every existing test lands the park before the switch back (`waitForEffects()`, or `parkLandAndShow`, which lands while parked). Fix: add an Engine test. I ran this one as a probe: it passes on HEAD and fails with the mutation.
   ```swift
   @Test(.timeLimit(.minutes(1)))
   func `a window whose park was still under way when the switch back was handled, and whose restore failed, is reported at the next scan`() async {
       let engine = await launchedEngine()
       windowSystem.holdsCalls = true
       await engine.process(.newWorkspace)
       await yield { windowSystem.heldCallCount == 1 }
       windowSystem.failingCalls = [.restore(terminal11, terminalFrame)]
       await engine.process(.switchTo(WorkspaceID(rawValue: 1)))
       windowSystem.releaseCalls()
       await engine.waitForEffects()
       #expect(windowSystem.frame(of: 11) == Frame(x: 1511, y: 941, width: 800, height: 500))
       scheduler.advance(by: .seconds(1))

       await engine.process(.observed(await observation()))

       let terminal11Key = engine.state.windows.values.first { $0.binding == terminal11 }?.key
       #expect(leftAtParkPoint.windows == [terminal11Key])
   }
   ```
   A core row where `.parkLanded` arrives after `.switchTo` (window shown) would also do.

2. **minor**, Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:24: `parkLanded` records any read-back top-left. The observation path that Issue 07 added does not: it skips a parked window centred on the main display (WorkspaceState+Observed.swift:269, `!isOnMain`). The read-back could return the window's old, on-screen position, for example when an app applies an AX move asynchronously or ignores it. `parkedTopLeft` would then hold an on-main point. If a later restore puts the window back on that same frame, the next scan's `before.windowsLeftAtParkPoint` reports it once as left at its park point, although it is visible (a spurious log line, since E3 is report-only). Fix: ignore a landing that would centre the window on the main display (top-left plus the `lastShown` size), as the observation path does, with a core test row. If this is accepted as is, say so in the handler's comment.

3. **minor**, .scratch/mvp-01-hardening/issues/08-e2e-tests-park-windows-the-way-macos-does.md (Comments): it is not verified on a real Mac (SW-24) that reading `kAXPositionAttribute` right after the set returns where macOS put the window. That risk is written only in work/08/discovery.md. Fix: at delivery, record it in the Issue's Comments so the human check (Issue 05 or the release gate) knows the live read-back still needs checking.

4. **nit**, Tests/KokoPlatformTests/EngineDispatchTests.swift:346: `windowSystem.parkLandsAbove = 40` now repeats the default. Keep it to pin the test against a later change of the default, or drop it. Either way, the test name already says what it is for.

5. **nit**, Sources/KokoPlatform/Accessibility/AccessibilityWorker+Windows.swift:54: `_ = try AccessibilityElement.perform(...)` is redundant now that `perform` is `@discardableResult`, and `restore` (line 41) does not use `_ =`. Drop the `_ =` for consistency.

## Checks run

- Typecheck: `swift build --build-tests` exit 0; `scripts/lint.sh` exit 0.
- Test files, each through `scripts/test-file.sh`, each exit 0. KokoCoreTests: ObservedTests (34), RandomSequenceTests (4), InvariantTests (14), RuntimeStateCodecTests (12). KokoPlatformTests: EngineDispatchTests (19), EngineEffectsTests (4), EngineMenuTests (2), EngineObservingTests (9), EngineRuntimeStateTests (9), EngineTests (6), EngineRandomSequenceTests (3), EngineHotkeyTests (8), EnginePointerTests (9), EngineTrustTests (6), DebugProbesTests (10), AccessibilityWorkerTests (4), AccessibilityPlanTests (4). The test verdict rests on these files.
- Probes, in a throwaway detached worktree at 7f78d41, since removed:
  - Fold disabled: EngineDispatchTests fails at :340. The fold is load-bearing.
  - `persist(from: before)` instead of `unwritten`: EngineRandomSequenceTests fails (write-before-effects and inputs checks). The runtime-state write of landed parks is covered there.
  - Landings recorded only when `.parked`: every test passes (finding 1).
  - The in-flight test from finding 1: passes on HEAD and fails with the mutation.
- Scope: the Sources changes (`WindowSystem.park` returns the read-back, the AX read, the dispatcher keeps landings, the Engine folds them in, `Event.parkLanded`) are what the Issue asks for with "make koko work that way". The GLOSSARY.md and mvp-01-one-display spec edits keep the "Park point" definition and the `observed` row true. No change to the re-park guards or cap (E8). `AccessibilityWorker.setPosition` is still used by `LiveWindowSystem.setPosition` (debug probes), so it is not orphaned. No scope creep found.
- Not checked: the full suite (deliver's), and anything on a real Mac (SW-24).

## Resolution

1. Fixed in b89e22d (name shortened to the line limit in 65e6c87). The reviewer's Engine test is in EngineDispatchTests, "a window whose park landed after the switch back, and whose restore failed, is reported at the next scan". With the handler mutated to record only `.parked` windows it fails at EngineDispatchTests.swift:361; on the unchanged source it passes.
2. Fixed in 59cbdb7. `.parkLanded` now ignores a read-back that, with the window's size (`shown` frame or `lastShown`), centres it on the main display, as `refresh` does with `!isOnMain` (WorkspaceState+Observed.swift:269). New ObservedTests row "back at its shown frame, where its park landed without moving it, on the main display" (window 12 landed at (700, 300), then seen there shown): it failed before the fix (ObservedTests.swift:437) and passes after.
3. Fixed in this commit: the Issue's Comments now carry the unverified live AX read-back (SW-24) for the human check. Deliver adds its own entry as usual.
4. No change: `parkLandsAbove = 40` is kept (EngineDispatchTests.swift:367) so the test stays pinned to a macOS-like offset if the default changes, which the review allows.
5. Rejected. Dropping `_ =` at AccessibilityWorker+Windows.swift:54 fails the build: `run`'s closure is then a single expression returning `AXUIElement`, so its result type is inferred as `AXUIElement`, which "does not conform to the 'Sendable' protocol" (error at :53), plus "result of call to 'run' is unused". `restore` (:41) has two statements, so its closure returns Void and needs no `_ =`.

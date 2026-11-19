VERDICT: APPROVED

## Acceptance criteria

- [met] Failing tests show the stale frame adopted, through both a move under way and a landing, and the window forgotten today. — I checked out the test-only commit b2c74df in a temporary detached worktree and ran `swift test --filter 'ObservedTests|EngineDispatchTests'`. It exited 1, and every new test failed on an assertion. The move-under-way test failed at EngineDispatchTests.swift:266 and the landing test at :282 (`recordedFrame(of: terminal11, in: engine) == rightHalf`): the stale frame was adopted. In the ObservedTests table, row (a) failed on `state.windows` at :297 (stale frame adopted). Row (b) failed on `state.windows` at :297 and on `state.workspaces` at :298, so the window left its workspace. Nothing passed early.
- [met] With the fix they pass; every existing test passes unchanged. — At HEAD, `scripts/test-file.sh Tests/KokoCoreTests/ObservedTests.swift` passed (31 tests) and `scripts/test-file.sh Tests/KokoPlatformTests/EngineDispatchTests.swift` passed (14 tests). `swift test --filter '^KokoPlatformTests\.Engine'` passed (70 tests in 10 suites, EngineRandomSequenceTests included), and so did `scripts/test-file.sh Tests/KokoPlatformTests/DebugProbesTests.swift` (10 tests, it also drives an Engine). Each result comes from its own exit status. `git diff main...HEAD --numstat -- Tests` shows only added lines (41/0 and 55/0), so no existing test changed. The full suite is deliver's to run.
- [met] The spec's `observed` row states the rule. — .scratch/mvp-01-one-display/spec.md:264 now has "A window koko is still moving keeps its recorded frame and does not leave.", word for word as the Issue gives it.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exited 0 and `scripts/lint.sh` exited 0, both run by me at HEAD. The targeted test files above pass. The full suite is deliver's to run.

## Findings

1. nit — Tests/KokoPlatformTests/EngineDispatchTests.swift:256: the move-under-way test only covers a move that is current in its lane (`holdsCalls` holds the restore, so it is `lane.current`). Nothing covers a move still pending behind another effect in the same lane. If someone later drops `lane.pending` from `EffectDispatcher.windowsBeingMoved` (EffectDispatcher.swift:129), no test fails. Fix (optional): add a case that holds a first call of the same app and checks a second window's queued restore, or accept the gap.
2. nit — Sources/KokoPlatform/Engine/EffectDispatcher.swift:128-132: `windowsBeingMoved(observedAt:)` writes "being moved" a second time. The re-park guard at :113-114 (`Lane.hasMove` plus `landing >= observed`) already encodes it, and the two copies can drift. Fix (optional): have the guard read `windowsBeingMoved(observedAt:)`, or leave as is. Each copy is small, and the Issue asked to keep the guards.

## Other checks

- Correctness: in `refresh` (WorkspaceState+Observed.swift:192-202), the set check comes after the left-alone and title refresh and after the parked branch. Parked windows (escape and re-park) are unchanged, as the Issue requires. Gone windows are decided before `refresh` (:51-54, :72), so a window being moved that closes still leaves. The tab-swap path (:100) uses the same `refresh` and gets the same rule.
- The Engine fills the field before `state.handle` and `didHandle` (Engine.swift:171-179). The observation's `time` is `scheduler.now` taken before the scan reads (Engine+Observing.swift:39). A landing during the scan therefore counts as `>= observed`, which matches the re-park guard. Landings are pruned to 60 s in `dispatchReparks`, which runs on every `observed` event.
- No existing test reads the filled field through `didHandle`. RandomEngineRun only records states (RandomEngineRun.swift:149, 557-560).
- SW-23: the core test asserts state and effects inline and calls `expectInvariantsHold`. SW-43: the core still reads no clock; the set comes from the Engine.
- Scope: the diff touches only the files the Issue lists, plus the workflow's discovery record. No scope creep.
- Test verdict rests on: Tests/KokoCoreTests/ObservedTests.swift, Tests/KokoPlatformTests/EngineDispatchTests.swift, the `^KokoPlatformTests\.Engine` suites (the test files for Engine.swift and EffectDispatcher.swift), and Tests/KokoPlatformTests/DebugProbesTests.swift.
- Not verified: behaviour on a real Mac; the fakes are the only evidence.

## Resolution

1. Fixed. Tests/KokoPlatformTests/EngineDispatchTests.swift adds `a scan that reads a window while its restore waits behind another in its app's lane keeps the restore's frame`: Terminal 11's restore is held, Terminal 12's restore waits behind it in the same lane, and a scan then keeps Terminal 12's restore frame. With `lane.pending` dropped from `EffectDispatcher.windowsBeingMoved` the test fails (checked, then reverted).
2. Rejected, left as is. Having the re-park guard read `windowsBeingMoved(observedAt:)` would either build the set once before the loop, which stops seeing a move the same batch enqueued earlier (the guard sees it today), or rebuild it over every lane for each park. Both copies are small, the Issue asked to keep the guards, and the reviewer marked this optional.

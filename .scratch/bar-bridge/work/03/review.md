VERDICT: APPROVED

## Acceptance criteria

- [met] The tests fail first, then pass; every existing test passes unchanged. — EngineBarSnapshotTests 8/8 and LiveDeskChangeNotifierTests 1/1 pass when I run them. Fail-first: I checked this myself with two probes, each reverted with `git checkout` and the worktree left clean. Removing the `snapshot != lastSnapshot` compare (Engine+RuntimeState.swift:95) fails the focus-change test and the quit test. Removing `await snapshotWriting?.value` from `quit()` (Engine.swift:182) fails the quit test. The build report describes the other mutations. Existing tests: `git diff main...HEAD` edits no existing test file. The only existing support file it changes is Support/FakeRuntimeStateFile.swift, whose new `log:` and `writeError` default to nil. Every Engine test file passes unchanged (EngineDispatch, Effects, Hotkey, Menu, Observing, Pointer, RandomSequence, RuntimeState, Engine, Trust), and so do the other FakeRuntimeStateFile users (DebugProbesTests, SingleInstanceTests). The full suite is deliver's to run.
- [met] `snapshot.json` never holds a desk newer than the last `state.json`. — Engine+RuntimeState.swift:68-80: the state-write task returns whether it succeeded. Lines 93-95: each snapshot task first waits for the snapshot task before it, then for its own state write, and returns if that write failed. State writes stay chained (line 69), so when state write k has finished, every state write before it has too. Tests: the order test asserts `[.stateWritten, .snapshotWritten, .deskChangePosted]`, the two-switches test asserts `maxInFlight == 1` and order `[1, 2, 1, 2]`, and the failed-state-write test asserts that no snapshot follows a failed `state.json` write.
- [met] No effect waits for a snapshot write. — `persist`'s `.other` case awaits only `writing` (Engine+RuntimeState.swift:39-40), and `process` waits for nothing else before it dispatches (Engine.swift:233-245). The hold test (EngineBarSnapshotTests.swift:118-148) holds the fake snapshot write, sees the switch's park and restores reach the fake window system, checks that the post waits for the release, and has a time limit so it cannot hang.

## Findings

1. minor — Engine+RuntimeState.swift:91 (with KokoSpacesApp.swift:80-92). `BarSnapshot(state:pid:appName:)` runs synchronously on the main actor in `startWrite`, before `persist` awaits the state write. Every change other than titles therefore calls `appName` once per distinct app before the event's effects are dispatched. The live lookup is an `NSRunningApplication.runningApplications(withBundleIdentifier:)` query, and when it finds nothing it falls back to `NSWorkspace.urlForApplication` plus `Bundle(url:)`, which goes to LaunchServices and the disk (SW-3 says no blocking work in async paths). The cost is small in the usual case, since members with windows are running apps. Still, an effect does wait for this part of the snapshot work. Fix (optional): build the projection inside the queued `snapshotWriting` task from the captured `state`, which is still on the main actor but after the effects dispatch, or cache names by bundle id in the composition root.
2. nit — Tests/KokoPlatformTests/EngineBarSnapshotTests.swift:140. The hold test never shows that the snapshot write was actually held when it checks the effects. Fix: add `#expect(snapshotFile.inFlight == 1)` next to `#expect(notifier.postCount == posts)`, so the test proves the effects landed while the write was pending, not before the write started.
3. nit — Sources/KokoPlatform/Engine/Engine+RuntimeState.swift:100. Snapshot write failures log under the `runtime-state` category. SW-28 asks for one category per area. The build report says so too. Fix (optional): give the bar snapshot its own logger category (for example `bar-snapshot`), or keep it and accept that the bar is part of the persistence area.

## Other checks

- Typecheck: `swift package resolve` exit 0, `swift build --build-tests` exit 0 with no warnings in its output, `scripts/lint.sh` exit 0.
- My test verdict rests on these files, each run separately with `scripts/test-file.sh` and each exit 0: EngineBarSnapshotTests (8), LiveDeskChangeNotifierTests (1), EngineRuntimeStateTests (9), EngineDispatchTests (20), EngineEffectsTests (4), EngineHotkeyTests (8), EngineMenuTests (2), EngineObservingTests (9), EnginePointerTests (9), EngineRandomSequenceTests (3), EngineTests (6), EngineTrustTests (6), DebugProbesTests (10), SingleInstanceTests (2), LiveSystemNotificationCenterTests (1).
- Spec decisions checked:
  - The snapshot is written from `persist` after `state.json`, and only when it differs from the last one written (line 95).
  - A title-only change writes no snapshot: the `.titlesOnly` and session-lock writes call `startWrite()` without one.
  - Encoding runs off the main actor (`@concurrent` encode, line 128).
  - The live file writes `.atomic` next to `state.json`, with the same folder construction as LiveRuntimeStateFile.
  - The notifier posts `dev.diegorv.koko-spaces.deskChanged` with `deliverImmediately: true`.
  - Both seams default to nil and are wired live in the composition root, with the pid and the app-name lookup.
  - Quit waits for the snapshot write and its post.
- Scope: Support/CallLog.swift and the `log:` / `writeError` additions to FakeRuntimeStateFile go beyond the Issue's file list. Both are needed for the "fakes record one shared call order" test and the failed-state-write test, so they are not scope creep.
- Not verified: anything on the real Mac (that the bar receives the post, that `snapshot.json` appears, that `appName` matches `lsappinfo`). Issue 05 covers it.

## Resolution

1. Fixed. `startSnapshotWrite` builds `BarSnapshot(state:pid:appName:)` inside the queued `snapshotWriting` task, after the state write it follows has succeeded, so the app-name lookups no longer run before `persist` awaits the write and the effects are dispatched.
2. Fixed. The hold test now yields until the snapshot write is in flight as well as the switch's calls landing, and asserts `snapshotFile.inFlight == 1` next to the post-count check.
3. Fixed. Snapshot write failures log under their own `bar-snapshot` category; `log` takes the logger, defaulting to `runtime-state`.

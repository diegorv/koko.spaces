# Issue 03 discovery: the Engine writes the snapshot and announces it

## Files that change

- `Sources/KokoPlatform/Engine/Engine+RuntimeState.swift:34-73`: `persist`'s `.other` case asks `startWrite` for a snapshot; `startWrite` keeps the state write's success and chains a snapshot step behind it.
- `Sources/KokoPlatform/Engine/Engine.swift:66-68,95-119,152-157`: new stored seams, init parameters (nil defaults, `pid`, `appName`), `snapshotWriting` chain, `lastSnapshot`; `quit()` also awaits `snapshotWriting`.
- New: `Sources/KokoPlatform/BarSnapshot/{BarSnapshotFile,LiveBarSnapshotFile,DeskChangeNotifier,LiveDeskChangeNotifier}.swift`.
- `Sources/KokoSpaces/KokoSpacesApp.swift:43-49`: wires the live file, notifier, pid and app-name lookup.
- Tests: `EngineBarSnapshotTests`, `LiveDeskChangeNotifierTests`, `Support/FakeBarSnapshotFile`, `Support/FakeDeskChangeNotifier`, plus `Support/CallLog` (the shared call order) and an optional `log` on `FakeRuntimeStateFile` (default nil, so existing tests are unchanged).

## Plan

1. Fakes + tests first (the eight the Issue names); see them fail to compile / fail.
2. Seams: `BarSnapshotFile.write(_:) async throws` (live: `snapshot.json` next to `state.json`, `.atomic`, `@concurrent`); `DeskChangeNotifier.post()` (live: `DistributedNotificationCenter` `deliverImmediately: true`, name injectable, default `dev.diegorv.koko-spaces.deskChanged`).
3. Engine: in `startWrite(withSnapshot:)` the state-write task returns `Bool`; `writing` stays `Task<Void, Never>` (a wrapper awaits it) so existing `await engine.writing?.value` lines stay unchanged. When asked and a snapshot file exists, build `BarSnapshot(state:pid:appName:)` on the main actor from the state written, and set `snapshotWriting = Task { await previousSnapshot; guard await stateWrite else return; guard snapshot != lastSnapshot; write(encode off main); lastSnapshot = snapshot; notifier?.post() }`. `process` awaits only `writing`, so effects never wait on it.
4. `quit()` awaits `snapshotWriting` after `writing`.
5. Composition root: `LiveBarSnapshotFile(bundleID:)`, `LiveDeskChangeNotifier()`, `ProcessInfo...processIdentifier`, app name = `NSRunningApplication.localizedName` else the bundle's `CFBundleDisplayName`/`CFBundleName`.

## Prior art

- `EngineRuntimeStateTests.swift:33-69` (engine builder, `run`), `EngineEffectsTests.swift:60-100` (switch via `.newWorkspace`/`.switchTo`, `windowSystem.calls`).
- `FakeWindowSystem` hold/release with continuations; `LiveSystemNotificationCenterTests` for the live post-and-receive test.
- Issue 02's `BarSnapshot.encoded()` gives the bytes.

## Defaults taken

- Seam defaults are `nil` (no file, no notifier): nothing is built or written, so other Engine tests see no change. `pid` defaults to 0 and `appName` to `{ _ in nil }`; only the composition root passes real ones.
- The title-only debounced write and the lock-forced title write never write a snapshot: titles are not in the projection.
- A failed snapshot write leaves `lastSnapshot` unchanged, so the next change compares against what is really on disk and retries.
- The quit test checks that `terminate(reply:)`'s reply comes after the held snapshot write and its post; "not yet returned" is checked after a bounded run of `Task.yield()`.

## Risks

- `Task.yield()` loops are not strict proofs of "not returned"; the order assertion after release is the deterministic part.
- App-name lookup runs on the main actor per write for each app (one `NSRunningApplication` query per bundle id): cheap, but on every non-title change.

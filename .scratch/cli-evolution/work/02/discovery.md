# Issue 02 discovery: the Engine answers a request after the state is written, with a revision

## Files that change
- `Sources/KokoPlatform/Engine/Engine.swift:146-155`: `Queued` (struct of event + `scanAskedAt`) becomes a private `Sendable` enum: `.event(Event, scanAskedAt:)` or `.request(@MainActor @Sendable () async -> Void)`, a closure that holds the typed reply continuation. `send` (`:217-227`) yields `.event`; `run` (`:250-256`) switches on it. New `perform(_:)` and `read(_:)` next to `send`; a not-`.enqueued` yield resumes at once (`shuttingDown` / nil).
- `Engine.swift:299-362`: the private `process(_:scanAskedAt:)` returns its effects (`@discardableResult`); its order is unchanged; a `defer` at its top bumps the revision, so both the `.quit` branch and the normal branch end with it. `process(_:)` (`:295`) drops the result.
- `Engine.swift`: two stored `@ObservationIgnored` properties, `revisionCounter = 0` and `lastRevisionKey = ReadModel.revisionKey(of: WorkspaceState())` (stored properties cannot live in an extension).
- New `Sources/KokoPlatform/Engine/EngineRequest.swift`: `EngineResolution`, `EngineMutation`, `EngineRefusal`, `EngineOutcome`, `EngineReply` (shapes as the Issue suggests). The envelope stays a private enum in `Engine.swift`, because `continuation` and the step are private there.
- New `Sources/KokoPlatform/Engine/Engine+Revision.swift`: `revision` (`"<pid>:<counter>"`), `bumpRevisionIfChanged()`.
- The mutation's handling (steps 1-7) is a private method in `Engine.swift`, since it calls the private step.
- `Sources/KokoCore/ReadModel/ReadModel.swift`: `static func revisionKey(of:) -> ReadModel` (titles stripped on a copy, `appName` nil).
- Tests: new `Tests/KokoPlatformTests/EngineRequestTests.swift`; `Support/FakeRuntimeStateFile.swift` gains `holdsWrites` + `release()`; `Support/CallLog.swift` gains `.replied`; `Tests/KokoCoreTests/ReadModelTests.swift` one test.
- `GLOSSARY.md:263-265`: Revision entry after Read model.

## Plan
1. ReadModel key test (fails), then `revisionKey(of:)`.
2. Fakes (hold, `.replied`), then `EngineRequestTests` (fails: no `perform`), then the envelope, the step returning effects, the revision, `perform`, `read`.
3. Glossary. Targeted checks: typecheck + lint, EngineRequestTests, ReadModelTests, and the guard suites (EngineTests, EngineRuntimeStateTests, EngineEffectsTests, EngineBarSnapshotTests, EngineVariantsTests, EngineRandomSequenceTests).

## Prior art
- Trusted launched Engine: `EngineEffectsTests.swift:37-47`; loop kept running with `engine.start()` as `EngineBarSnapshotTests.swift:176`.
- Title-only observation: `EngineRuntimeStateTests.swift:19-30`. Arrangement A click: `EngineBarSnapshotTests.swift:219-248`.
- Held write: `FakeBarSnapshotFile.swift:14-16,30,36-42`. Hung app: `EngineDispatchTests.swift:249-261`.
- Not ready: `FakeWindowSystem.holdsObservations`. Revoked: `FakeTrustSource.report(false)`.

## Risks
- `perform` tests need a running loop; after `finish()` it answers `shuttingDown`. Tests start the loop with `engine.start()` and queue behind the launch, so a mutation sees a launched state.
- The hung-app test leaves a 10 s sleeping lane; it does not await the loop, as the existing hung-app test.
- Landed parks are folded in the next step, so "engine.state equals the pure reducer's result" is checked from a fresh launch with no park pending.

## Defaults taken
- The envelope lives in `Engine.swift`, not `EngineRequest.swift` (visibility of `continuation` and the step).
- A read and a mutation share one envelope case: a main-actor async closure that resumes its own continuation.
- `EngineReply` for a refusal carries the current revision (spec's error reply has one).

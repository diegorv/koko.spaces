# 29 discovery: the mirror problem line, the day file's own error, the burst settings, native tiling

No `spec.md` in the feature folder; the Issue holds the decisions. Lines at e02d61f0 (Issue 15 merged). Repeats `work/27` (temp-folder `EventLogFile`, `VariantMirrorRecoveryTests.launch(logFile:writer:)`, `LiveSettingsFileTests.loadLogged`); only what differs is below.

## Files that change

- `Sources/KokoPlatform/Engine/Engine+VariantRecovery.swift:43-46` (`reportMirrorProblem`): `eventLog.with(.variantRecovery).logError(action, error)`.
- `Sources/KokoPlatform/Engine/Engine+Settings.swift:312-315` (catch of `writeSettings`): one action text when `SettingsWritePreparationFailure`, another for the write itself; the `cause` unwrap stays, so the type is the underlying error's.
- `Sources/KokoPlatform/EventLogFile/EventLogFile.swift:150`: `<Type> <code>` public, the error private.
- `Sources/KokoPlatform/Settings/LiveSettingsFile.swift:91-95`: the loaded line gains `fillFrameTolerance`, `restoreBurstSeconds`, `restoreBurstGapSeconds`, `restoreBurstStartSeconds` (`UserSettings` fields). `WaitingPlaceSettings.logText` untouched.
- `Sources/KokoPlatform/Engine/Engine.swift:287-290` (`watchTrustAndTiling`): the detector closure also writes `native tiling on|off` via `eventLog.with(.app)`, default level (notice). No gate: `LiveNativeTilingDetector.read` (`:45-50`) reports only the first reading and a change.
- Tests: `VariantMirrorRecoveryTests` (archive failure `:152-180` with a log file; the two settings-write texts), `LiveSettingsFileTests:37-63` (expected loaded line gains the four values; one load with a non-default tolerance), `EngineTrustTests` (native tiling lines; the trust test `:24-40` filters to category `trust`, since start now writes a tiling line too).
- `docs/spec/persistence-and-recovery.md:253`: the loaded line example, the mirror problem line, the tiling line.

## Plan (tests first, each seen failing)

1. Archive failure with a temp-folder log: one `variant-recovery` `.error` record, text `<action>: NSError <code>`, private part holding the archive path. Then `reportMirrorProblem`.
2. Settings write failure before writing (settings.json replaced by a directory, real `save`) and in the write (writer throws `CocoaError(.fileWriteNoPermission)`): two different action texts. Then the catch.
3. Load test with `fillFrameTolerance: 4`, and the updated defaults line. Then the line.
4. Engine test with `FakeNativeTilingDetector(initial: false)`, `report(true)`: `native tiling off`, `native tiling on`, category `app`, notice. Then the closure.
5. EventLogFile change (read-only check: no test can read the unified log), docs, lint.

## Defaults taken

- Action texts: `Settings write failed before writing. Check settings.json access and retry.` and `Settings write failed while writing. Check settings.json access and retry.`
- The action keeps its final period (the archive text is shared with the HUD), so the line reads `…relaunch.: NSError 512`. A Cocoa error's runtime type is `NSError`, so that is the type the line and the tests name.
- Burst values written as `name value`, comma-separated like the rest of the line, Doubles as Swift prints them (`8.0`).
- The unified-log append line: `cannot append to the event log: <Type> <code> <error>`, the error `.private`.
- "An unchanged reading writes none" rests on the detector's gate, covered by `LiveNativeTilingDetectorTests` "the setting is reported at start and again when koko becomes active and it changed".

## Risks

- Other tests that compare a launched Engine's full record list now see a `native tiling off` record (category `app`); run the files that read the day file and filter by category where needed.
- None of the four depends on the display count.

VERDICT: APPROVED

Reviewed `git diff main...HEAD` (c79ab0ac..be8adeeb) in the worktree against Issue 29, the logging-audit report's D4 and the line-shape rules in its section 6.3, and docs/spec/persistence-and-recovery.md.

## Acceptance criteria

- [met] **The mirror problem:** — (1) Every caller writes `<action>: <Type> <code>` at .error in `variant-recovery`, with the description private. `Engine+VariantRecovery.swift:43-45` is now `eventLog.with(.variantRecovery).logError(action, error)`, and `EventLog.logError` (`EventLog.swift:42-46`) writes `"\(message): \(type) \(code)"` at `.error` with `String(describing: error)` as the private part. `grep reportMirrorProblem Sources` finds exactly the three callers: the archive at `Engine+VariantRecovery.swift:95`, the unverifiable mirror at `:134` and the settings write at `Engine+Settings.swift:317`. All three go through this one function. VariantMirrorRecoveryTests "a failed archive writes its action with the error's type and code, and the error private" checks the type, a numeric code, `.error`, the private path and no path in the text. No test drives the unverifiable-mirror caller, but it shares the same one-line function. (2) The two stages give different texts. `Engine+Settings.swift:315-319` picks `before writing` when the error is a `SettingsWritePreparationFailure` and `while writing` otherwise. This is the same test that sets `mirrors.uncertain` at `:322`. "a settings save that failed before writing and one that failed in the write say which" gets the first failure from the real `LiveSettingsFile.save` against a directory in place of settings.json. It gets the second from a writer that throws `CocoaError(.fileWriteNoPermission)`, and it asserts both texts, including the exact `…while writing. …: NSError 513` at `.error`. If the two branches were swapped, the test would fail.
- [met] **The day file's error:** the unified-log line for a failed append holds no path in its public part. This is checked by reading the code, since a test cannot read the unified log. — Checked by reading `EventLogFile.swift:150-154`. The public interpolation is only `typeAndCode`, which is `"\(Swift.type(of: error)) \((error as NSError).code)"`: a type name and an integer, with no path. The error itself, which holds the `NSFilePathErrorKey` path that `:146` builds, is interpolated with `privacy: .private`. The logger is the `event-log` category (`:28`), so the line goes to the unified log only.
- [met] **The burst settings:** — (1) `LiveSettingsFile.swift:92-99` appends `fillFrameTolerance`, `restoreBurstSeconds`, `restoreBurstGapSeconds` and `restoreBurstStartSeconds` to the `settings.json loaded:` line. LiveSettingsFileTests checks the exact line with non-default values (4.0, 90.0, 5.0, 240.0) and with the defaults (8.0, 60.0, 10.0, 180.0). (2) The `processed` line is unchanged. The diff touches neither `Tests/KokoPlatformTests/EventLogLineTests.swift` nor `WaitingPlaceSettings.swift`, and I ran `scripts/test-file.sh Tests/KokoPlatformTests/EventLogLineTests.swift`: exit 0, 66 tests passing.
- [met] **Native tiling:** the first reading and each change write one `native tiling on|off` line, and an unchanged reading writes none. — `Engine.swift:289-295`: the detector closure writes `native tiling on|off` through `eventLog.with(.app).log(...)`, which uses the default level, recorded as notice. EngineTrustTests "the first native tiling reading and each change reach the day file in category app" checks `["native tiling off", "native tiling on"]`, `[.app, .app]` and `[.notice, .notice]`. "An unchanged reading writes none" rests on `LiveNativeTilingDetector.read`'s `guard now != isOn` (`LiveNativeTilingDetector.swift:45-50`), as the Issue says. LiveNativeTilingDetectorTests "the setting is reported at start and again when koko becomes active and it changed" posts an unchanged activation and expects `[true, false]`; I ran it and it passed. The launch line still comes first in each run, because `KokoSpacesApp.init` writes it before `engine.start()`.
- [met] **Tests, written first and seen failing:** — The four tests exist and pass at HEAD: the archive-failure test with a temp-folder `EventLogFile` (`VariantMirrorRecoveryTests.swift:225-248`: type in the text, `privatePart` containing `variant-recovery`, no folder path in the text), the two settings-write texts (`VariantMirrorRecoveryTests.swift:250-288`), a `LiveSettingsFile` load with `fillFrameTolerance: 4` (`LiveSettingsFileTests.swift:37-70`) and an Engine test with `FakeNativeTilingDetector` (`EngineTrustTests.swift:44-60`). Main's code would fail each one: it wrote `<action> (error <code>)` with no private part, a loaded line without the four values, and no tiling line. I took the red-first order from the build report and the commit layout; I did not replay it.

## Checks run by this review

`relay check-records` listed no record for this tree ("no record of this tree"), so I cited 0 test files from records and ran 12 myself. Each was a separate call under `relay timeout`, and I read each result from its own exit status:

- Typecheck: `swift build --build-tests && scripts/lint.sh` (540 s bound), exit 0.
- `scripts/test-file.sh` on each file below (300 s bound), exit 0 each:
  - VariantMirrorRecoveryTests: 18 tests
  - LiveSettingsFileTests: 23
  - EngineTrustTests: 8
  - EventLogLineTests: 66
  - EngineDispatchTests: 58
  - EventLogFileTests: 10
  - AccessibilityFailureTests: 5
  - LiveCommandSocketTests: 17
  - EventLogTests: 4
  - EngineSettingsTests: 18
  - EngineTests: 9
  - LiveNativeTilingDetectorTests: 6

The test verdict rests on these 12 files. They are the changed test files, plus the test files of every source file the diff changes, plus every test file that reads a launched Engine's day file and could now see the new `app` tiling record. The runner stopped no command at its bound. Not run: the full suite and e2e, which the ship driver runs. D4 holds: no new line is in category `events`, and none starts with an oracle prefix.

## Findings

1. minor — `Sources/KokoPlatform/Engine/Engine+VariantRecovery.swift:44`. The action passed to `logError` is the HUD sentence, final period included, so every mirror line reads `…and retry.: NSError 513` or `…and relaunch.: NSError 512`. The other `logError` callers (`LiveSettingsFile.swift:158-180`, `Engine+RuntimeState.swift:27-133`) pass actions with no trailing period. The build report names this as a default it chose, and the spec example at `docs/spec/persistence-and-recovery.md:253` documents it. Fix, optional: drop one trailing `.` from `action` before `logError`, then update the two test texts and the spec example. It does not block approval: the Issue sets no punctuation, and the line still parses as `<action>: <Type> <code>`.
2. nit — `docs/spec/permissions-and-setup.md:127`. The evidence still says "(the tiling state feeds only the menu and the setup window)", but the detector closure now also writes a log line. Fix: add "and the `native tiling` log line", or point to persistence-and-recovery.md.
3. nit — `Tests/KokoPlatformTests/VariantMirrorRecoveryTests.swift:280-281`. The before-writing case checks only the prefix `…: NSError `, so the code that the directory-for-a-file failure reads with is unpinned. That is acceptable, since the code comes from Foundation. No change needed unless the owner wants the code pinned.

## Resolution

- Finding 1 (minor), fixed: `reportMirrorProblem` drops the HUD sentence's final period before `logError`, so mirror lines read `…and retry: NSError 513`. The three expected texts in VariantMirrorRecoveryTests and the example in docs/spec/persistence-and-recovery.md follow; the test file failed with the new texts before the change and passes after it.
- Finding 2 (nit, docs), fixed: docs/spec/permissions-and-setup.md's evidence now names the `native tiling` log line and points to persistence-and-recovery.md.
- not fixed (nit): `Tests/KokoPlatformTests/VariantMirrorRecoveryTests.swift:280-281`. The before-writing case checks only the prefix `…: NSError `, so the code that the directory-for-a-file failure reads with is unpinned. That is acceptable, since the code comes from Foundation. No change needed unless the owner wants the code pinned.

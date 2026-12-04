# 05 discovery: every Logger through EventLog, a timed effect failure line, once-per-window lines

No spec.md; the Issue holds the evidence, report.md 2.2, 6.3, D8 and rows P1-04, P1-63, P1-67, P1-70, P2-13 the background. Lines at a21ede88 (`Sources/` as at 62443f28). Assumed from the earlier work folders, to re-check: 01 `Category.unknown(String)` with a hand-written `init?(rawValue:)`, `LiveSettingsFile.loadReportingOutcome`, and the launch record logged after the settings load and `BootSessionReader.current()` (`KokoSpacesApp.swift:41-58`); 02 `flushEventLog` and its `quit flushed` lines in `Engine+Termination.swift`, and `trustedEngine`'s `eventLog:` parameter in `EngineDispatchTests`; 03 `EventLog.subsystem`, `EventLog.testSubsystem`, the init's `subsystem:` parameter and `Tests/KokoPlatformTests/Support/RecordingEventLog.swift` (`log(_:)`, `records()`); 04 `ErrorLogText` (`publicPart`, `privatePart`) at every error site below. 02 and 03 are not in Blocked by; the run order lands them first.

## Files that change

- `Sources/KokoCore/EventLog/EventLogRecord.swift:3-13`: `Category` gains the 18 names it lacks (the 17 routed ones and `event-log`), raw values as today's Logger categories; Issue 01's `init?(rawValue:)` knows them. `CommandParser.swift:480` and `KokoCommandHelp.swift:121` say `--category <name>`; the refusal at :503 reads `log --category needs a category koko writes: <text>`.
- `Sources/KokoPlatform/EventLogFile/EventLog.swift:5-46` (D8): a sink, a `Mutex` of subsystem and `EventLogFile?` (SW-9), with one process-wide instance: test subsystem and no file until set. An `EventLog` with no `file:` takes the sink's file at log time; Issue 03's default `subsystem:` becomes the sink's. `with(_ category:)` keeps subsystem and file. `EventLogFile.swift:24` (`event-log`, the Logger kept) takes the sink's subsystem.
- `EffectDispatcher.swift`: `eventLog.with(.effects)` replaces :26 (doc :42). The :76-80 default logs `re-park capped window <k> (3 in 60 s), left alone` at notice; :139-141 call `reparkCapped` only when the window had no line within `reparkPeriod` (a `[WindowKey: Duration]` beside :58). :233 `.debug` through it. `carryOut` (:249) reads `scheduler.now` first; :285-289 log `effect not carried out: <summary>: <publicPart> after <ms> ms` with the private part, or `<summary>: cancelled after <ms> ms` for a `CancellationError`, both `.error`.
- `Engine.swift:189, 216-220, 509`: `observing` through `eventLog.with(.observing)`; a `Set<WindowKey>` replaced by each observation's `windowsLeftAtParkPoint` list, and `leftAtParkPoint` runs for the windows new to it only.
- `Engine+Trust.swift:8, 20, 28`, `Engine+Termination.swift:9, 19, 33-34` (and Issue 02's lines), `Engine+RuntimeState.swift:10-11, 123, 138-144`, `Engine+VariantRecovery.swift:35-40, 63-64`: `eventLog.with(<category>)`; the static `log` helper takes an `EventLog`.
- `LiveCommandSocketServer.swift:21, 28-29` and its 12 sites (:65-320): through `requestLog`; `send` (:312) takes `log:` from `answer` (:287).
- `EventLog(<category>)` on the process sink: `CarbonHotkeyRegistry.swift:15, 57, 90`, `TCCAccessibilityEntryResetter.swift:8, 19, 21`, `LiveMouseTap.swift:19, 58`, `PointerService.swift:34, 99`, `LaunchAtLogin.swift:21, 54`, `SingleInstance.swift:6, 15`, `AppDelegate.swift:16, 34, 38`, `KokoSpacesApp.swift:13, 95, 111, 122`.
- `LiveSettingsFile.swift:16, 63-82, 143-176`, `BootSessionReader.swift:10-27`: all their lines are logged inside `load` and `current()`, which run before Issue 01's launch record. `loadReportingOutcome` and a new `BootSessionReader.read()` return the lines (level, public, private part); `load` and `current()` log them at once, so their tests are unchanged.
- `KokoSpacesMain.swift:14-15` sets koko's subsystem before `SingleInstance`. `KokoSpacesApp.swift` sets the sink's file right after Issue 01's launch record, then logs the returned settings and boot lines.
- `scripts/lint.sh`: `Logger(subsystem:` in `Sources` outside `EventLog.swift` and the `event-log` line of `EventLogFile.swift` fails the check.

## Plan (each test written and seen failing first)

1. `Tests/KokoCoreTests/CommandParserTests.swift`, `CommandParserTests`: `log --category accepts every category koko writes` (arguments: the 19 Logger names); the :1126 row becomes `(["log", "--category", "x"], "log --category needs a category koko writes: x")` (`pointer` is a known name after this Issue). `Tests/KokoCoreTests/KokoCommandTests.swift`, `KokoCommandTests`: `log --category effects keeps the effects records`. Then the cases and the usage text.
2. `Tests/KokoPlatformTests/EventLogTests.swift`, `EventLogTests`: `a line in each routed category reaches the file with its category and level` (arguments: the 17 names and `socket`, through `RecordingEventLog.log(_:)`); `a log made for another category keeps the file`; `a sink line before its file is set stays out of the file, and one after reaches it`; `an unset sink gives the test subsystem`. Each sink test builds a local sink and never sets the process one: Issue 03's test-only defaults (Engine, HUD, socket server) have no file, so a file on the process sink would draw the parallel test run into it. Then the sink and `with(_:)`.
3. `Tests/KokoPlatformTests/EngineDispatchTests.swift`, `EngineDispatchTests`, the Engine on `RecordingEventLog.log(.events)` through Issue 02's `trustedEngine(eventLog:)`:
   - `a failed restore writes one effects error record with its summary and how long it took`: the failing restore held while the clock advances 250 ms; one `.error` record, prefix, `restore of window <k>`, `after 250 ms`;
   - `a park cancelled by a revocation writes cancelled and no error code`: `hungPIDs = [501]`, a kept `FakeTrustSource` reports false; text ends `: cancelled after 0 ms`;
   - `a window past the re-park cap for several observations writes one re-park capped record`; `a window left at its park point writes one record, and one more only after it was seen elsewhere`: no `reparkCapped`/`leftAtParkPoint` closures.
   Then the dispatcher and Engine changes.
4. The lint fence first: the typecheck fails naming the 18 declarations. Route the rest, the loaders' returned lines and the root until it passes.
5. `scripts/test-file.sh` on the suites above and `LiveSettingsFileTests`, `BootSessionReaderTests`, `SingleInstanceTests`, `LiveCommandSocketTests`, `EngineTrustTests`, `EngineQuitSavesArrangementTests`; the typecheck.
6. AC4: after the suite's `swift test`, `log show --last 10m --predicate 'subsystem == "dev.diegorv.koko-spaces" AND process == "swiftpm-testing-helper"'` prints nothing and the `.tests` subsystem prints lines (as Issue 03 step 5). `E2E: quick` after the merge.

## Prior-art tests

- `EventLogTests.swift:16-20, 49-63` (read back, levels); Issue 03's `RecordingEventLogTests`. `Mutex`: `AccessibilityWorker.swift:122`.
- `EngineDispatchTests.swift:62-74` (`trustedEngine`), :515-528 (hung app), :532-569 (re-park cap), :705-721 (failed restore); `EngineTrustTests.swift:44-50` (revocation).
- `KokoCommandTests.swift:798-808, 833-842` (`runLog`, `--category`); `CommandParserTests.swift:1104-1131`.

## Defaults taken

- D8 (recommended, open at triage): the process sink serves the app layer and the Live* services; the Engine and the dispatcher derive their categories from the injected `eventLog`; the socket server uses its `requestLog`. D10 via Issue 03.
- The sink is set after Issue 01's launch record, so that record stays first; the settings and boot lines are returned and logged after it, so they reach the file (set later with nothing returned, AC3 would keep every `settings` line out).
- D5 (b): the bundle id stays public. D1: public part only until Issue 21. D2: the :233 `.debug` line stays unified-only until Issue 06. D11 via Issue 04.
- `<ms>`: whole ms on the scheduler clock, from the call's start (the first attempt, if slow-app-moves 01 landed). A cancellation logs `.error`, with no private part.
- P1-67's text replaces `escaped again past the re-park cap` (no reader in `e2e/`, `docs/`, `scripts/`, `skills/`). The filters sit before the injected closures, so :555-568 and :705-803 hold.
- A window leaves the park-point set when an observation does not list it: seen elsewhere, being moved, or its app unread. The last two re-arm the line; rare.
- A value that is private today or after Issue 04 goes in `log(_:private:)`, never the public text: the URL (`AppDelegate.swift:34, 38`, default privacy), the socket path (`LiveCommandSocketServer.swift:65, 147`) and the point (`EffectDispatcher.swift:233`), with `separator: ": "` (`" "` for the point) so the unified-log text stays; the error sites take `ErrorLogText`'s parts. A private value mid-line (`Engine+Termination.swift:33-34`, `Engine+VariantRecovery.swift:63-64`) moves to the end; the public words keep their order. The archive notice stays in `variant-recovery`. No test reads these back: check by reading, as Issue 04 step 5.
- The `--category` refusal lists no names: 20 do not fit a usage line.
- Issue 02's `quit flushed` lines go through `termination`; the finished file drops them, so they stay unified-only.
- "One line from each category" is tested at the `EventLog` level; the lint fence proves no site bypasses it.

## Risks

- SW-16 forbids a shared static outside the root, and the D8 sink is one; Issue 20 records it with SW-28.
- slow-app-moves 01 edits the same catch: if it lands first, `failingCalls` (`cannotComplete`) retry for 30 s, so the test advances past that; keep its debug lines.
- pid 501 may be a real process on the Mac, so the failure test does not pin the app in the summary.
- AC4's `log show` reads the whole Mac: a `swift test` of older code in another worktree shows lines.
- Nothing routed is in `events`, so the oracle and `E2E: quick` should see no change.

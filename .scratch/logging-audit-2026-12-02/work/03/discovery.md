# 03 discovery: keep tests out of koko's unified log

> Triage note, 2026-12-03: the Issue was cut to the process term. Out of scope now: the test subsystem (`EventLog.subsystem`, `testSubsystem` and the three defaults), the hand-built test logs, `RecordingEventLog` and its test, the Engine default test, and the edits to `docs/swift.md`, `docs/manual-checks.md` and `docs/spec/persistence-and-recovery.md`. In scope: the oracle predicate at `e2e/src/oracles/events.ts:119`, its pin (now `events.test.ts:121`, not `:103`), `skills/koko/SKILL.md:124` and `scripts/smoke/unplug.py:109`. Plan steps 1 and 4 (the script part) and 6 remain.

No spec.md for this feature; the Issue holds the evidence, report.md 4.4 (M3), 5.4 (P1-07) and D10 the background. Prior art for a read-back sink: `Tests/KokoPlatformTests/EventLogTests.swift:9-20`.

## Files that change

- `Sources/KokoPlatform/EventLogFile/EventLog.swift:10-19`: `package static let subsystem = "dev.diegorv.koko-spaces"`, `package static let testSubsystem = "dev.diegorv.koko-spaces.tests"`, a stored `package let subsystem`, and `init(_:file:subsystem: String = EventLog.subsystem)` builds its `Logger` from it. The doc at :5-9 ("with none (the tests)") says tests log under `testSubsystem`.
- The three defaults only tests use become `EventLog(<category>, subsystem: EventLog.testSubsystem)`: `Engine/Engine.swift:208` (and its doc at :194-195), `HUD/LiveHUD.swift:26`, `CommandSocket/LiveCommandSocketServer.swift:50`. The app passes its own (`KokoSpacesApp.swift:34, 61, 66, 105`); unchanged.
- Hand-built `EventLog`s in tests, under the real subsystem today, pass `subsystem: EventLog.testSubsystem`: `EventLogTests.swift:25, 26, 52` (they log `#3 switchToNumber 2 queued 1 effects 3` in `events`), `LiveCommandSocketTests.swift:209`, and the two Issue 02 adds to `EngineDispatchTests` (the quit test's `EventLog(.events, file:)` and the `eventLog:` default of `trustedEngine`), which log `#<n> quit` in `events`. Re-grep `EventLog(` under `Tests/` for any other.
- New `Tests/KokoPlatformTests/Support/RecordingEventLog.swift` (SW-42 helper): a final class over `EventLogFile(folder:)` in `temporaryDirectory/koko-event-log-<UUID>`. `log(_ category:) -> EventLog` logs under the test subsystem into that file; `records() async throws -> [EventLogRecord]` awaits `finish()`, decodes with `EventLogRecord.records(in:)` and removes the folder.
- `e2e/src/oracles/events.ts:119`: the predicate gains ` AND process == "KokoSpaces"`.
- The same term in `docs/swift.md:81` (which becomes `log stream --level debug --predicate …`), `docs/manual-checks.md:37, 63, 363, 430`, `docs/spec/persistence-and-recovery.md:242` (both forms), `skills/koko/SKILL.md:124`, `scripts/smoke/unplug.py:109`.

## Plan

1. AC3: `e2e/src/oracles/events.test.ts:103` (test `lines that are not JSON or have no eventMessage are skipped`) expects the process term; `cd e2e && bun test src/oracles/events.test.ts` fails; change `events.ts:119`; green.
2. AC5: `Tests/KokoPlatformTests/RecordingEventLogTests.swift`, suite `RecordingEventLogTests`, test `a line written through the sink is read back with its category, level and text, and its folder is removed`: an `.error` line in `events` and a notice in `socket` come back with those categories, levels and texts, and the folder no longer exists. It fails to compile; add `subsystem:` and the sink; `scripts/test-file.sh Tests/KokoPlatformTests/RecordingEventLogTests.swift`.
3. AC1: `Tests/KokoPlatformTests/EngineTests.swift`, suite `EngineTests`, test `an Engine built with no event log logs under the test subsystem`: `makeEngine().eventLog.subsystem == EventLog.testSubsystem` (helper at :36). It fails; switch the three defaults and the four hand-built sites; green.
4. AC4: the doc and script edits; `python3 -m py_compile scripts/smoke/unplug.py`.
5. AC2: after the suite's `swift test`, `/usr/bin/log show --last 10m --predicate 'subsystem == "dev.diegorv.koko-spaces" AND category == "events" AND process == "swiftpm-testing-helper"'` prints no line, and the same predicate with `dev.diegorv.koko-spaces.tests` prints some, so the first is not empty only because nothing ran.
6. AC6 is live (`E2E: zones-01` during a `swift test`), after the merge.

## Prior-art tests

- `Tests/KokoPlatformTests/EventLogTests.swift:9-20, 49-63`: temporary folder, `finish()`, `EventLogFile.read`, `EventLogRecord.records(in:)`, category and level assertions.
- `e2e/src/oracles/events.test.ts:97-103`: the assertion on the `log stream` arguments.

## Defaults taken

- D10 (recommended, open at triage): both halves, the test subsystem and the process term.
- The defaults change instead of being removed: removing them means passing `eventLog:` at 45 `Engine(` calls in 26 test files and 5 socket-server calls.
- The Issue lists no test for AC1: the Engine default is pinned through `engine.eventLog.subsystem`; the HUD and socket defaults are private, so the AC2 log check covers them.
- "One form" is one predicate, `subsystem == "dev.diegorv.koko-spaces" AND process == "KokoSpaces"`, plus `AND category == "events"` for the events alone. Live reads use `log stream --level debug`; steps that count past lines keep `log show --last <t>` with their window, flags and path (SKILL.md keeps `/usr/bin/log` and `--info`).
- The hand-built sinks in `EventLogTests` and `LiveCommandSocketTests` only gain `subsystem:`; `EventLogTests.swift:44-46` read the raw bytes, which `records()` deletes.
- The sink is read once (`records()` removes the folder); a test that never reads it leaves the folder in the temporary directory.
- The process is `KokoSpaces`, the bundle's executable (`scripts/bundle.sh:45`) and the name in the Issue's run table.

## Risks

- Assumed from Issue 01: records gain `seq` and a millisecond time, and the composition root, not `EventLogFile`, writes the `launch` record; if the file writes it, the sink test sees it first. From Issue 02: `EventLogFile(folder:)` keeps defaults for any new writer or cap parameter, and `finish()` still waits for every queued record. Re-check `EventLog.swift:10-19` after both.
- The 19 bare `Logger`s still log under the real subsystem in other categories until Issue 05, so AC2 is checked on `events` only.
- AC2 reads the whole Mac's store: a `swift test` on old code in another worktree at the same time shows lines. Narrow with `senderImagePath CONTAINS "<worktree>"` (from memory; confirm with `log help predicates`).
- A production call that omits `eventLog:` would log under the test subsystem and the oracle would see no events from it.
- The process term does not tell two koko builds apart (`work/persistence.md` L12).

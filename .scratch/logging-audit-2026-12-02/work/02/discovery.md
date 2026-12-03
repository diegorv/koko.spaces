# 02 discovery: quit flushes the day file, a failed write leaves a gap line, a day stops at its cap

> **Triage note, 2026-12-02.** Written before Issue 02 was cut to its bounded quit flush. Out of scope now: the writer seam `appendLine`, the gap line, `maxDayBytes` and the cap (plan steps 1 and 2). Still useful: the Engine side (step 3, `flushEventLog`, the 1 s bound on `scheduler`, the continuation gate). Issue 22 routes the `termination` lines through `EventLog` before this runs; re-check every line number.

No spec.md; the Issue holds the evidence, report.md section 7 (D3) and work/persistence.md (D5) the background. `git diff 62443f28 HEAD -- Sources Tests` is empty, so the Issue's lines hold. Assumes Issue 01 landed (work/01): `EventLogRecord.seq: Int?`, stamped in `EventLogFile.write` from a `Mutex<Int>` next number, and a millisecond time from one shared static `ISO8601FormatStyle`. Line numbers here are at a21ede88, before Issue 01 moves `EventLogFile.swift` and `EventLogFileTests.swift`.

## Files that change

- `Sources/KokoPlatform/EventLogFile/EventLogFile.swift`
  - :20-22 add `defaultMaxDayBytes`. :30-41 `init` takes `maxDayBytes` and a writer seam `appendLine: @Sendable (Data, URL) throws -> Void`, default the live `open`/`write` of :103-105 moved to `package static func appendLine`.
  - :36-40 the writer task keeps local state: lost count, first lost time, last code; the current day's name, bytes and capped flag.
  - :57-66 a count of records queued and not yet written, in Issue 01's `Mutex` or one beside it (SW-9); `finish()` becomes `@discardableResult ... -> Int`, that count when it was called.
  - :92-110 `append`: a capped day's record is dropped before any I/O. A pending gap line goes in the same `appendLine` call as the record. A throw anywhere in :97-106 adds 1 to the lost count. The record that brings the day to `maxDayBytes` or more gets the `log capped` line appended in the same call. The :108 Logger line stays (Issue 04).
  - :5-17, :92-93 doc comments: the quit flush, the gap line, the cap.
- `Sources/KokoPlatform/Engine/Engine+Termination.swift`: :7 add `flushTimeout = .seconds(1)`. :37-43 `replyToTermination` cancels the 3 s timeout; with a flush it starts it once, schedules the 1 s bound on `scheduler`, and replies once from whichever ends first. After the flush: `terminationLogger.notice("quit flushed <k> records in <ms> ms")`, ms from `scheduler.now`. A later call (quit ending after the timeout) does nothing. Comment :11-15.
- `Sources/KokoPlatform/Engine/Engine.swift`: init param after `eventLog` (:208) `flushEventLog: (@MainActor () async -> Int)? = nil`, stored by :84; the flush task and its bound beside :140-144; init doc :191-195.
- `Sources/KokoSpaces/KokoSpacesApp.swift:56-66`: pass `flushEventLog: { await eventLogFile.finish() }`. `AppDelegate.swift:18-24` unchanged.

## Plan (each test written and seen failing before its step)

1. `Tests/KokoPlatformTests/EventLogFileTests.swift`, `EventLogFileTests`: `` `after failed appends the next record is preceded by one gap line with the count, the code and the first lost time` ``. The writer throws `NSError(domain: NSPOSIXErrorDomain, code: 28)` twice, then calls `appendLine`: no day file while failing, then exactly [gap `.error` `log gap: 2 records not written (28) since <first time>`, record 3]. Red: no seam. Then the seam and the gap.
2. Same suite: `` `a day that reaches its cap gets one capped line and takes no later record` ``, `` `after a capped day the next day is written and the prune removes an older day, not the capped one` `` (cap 3 lines; total above capped day plus today, below that plus the older day), `` `a relaunch on a capped day writes no second capped line` `` (a second `EventLogFile` on the folder). Red: no `maxDayBytes`. Then the cap. No prune change: oldest first (:127-131) with a day cap below the total gives criterion 5; the test pins it.
3. `Tests/KokoPlatformTests/EngineDispatchTests.swift`, `EngineDispatchTests`, under MARK Quit and logout (:896): `` `at quit the last line logged is in the day file when termination is answered` `` (`EventLog(.events, file:)` on a temp folder, flush `{ await file.finish() }` that sets a flag after; the reply finds the flag and the `#<n> quit` record via `EventLogFile.read`), `` `with one app hung, a flush that never returns still lets termination be answered 1 s after the timeout` `` (advance 3 s, then 1 s minus 1 ms: 0 replies; 1 ms more: 1). Red: no `flushEventLog`. Then the Engine and the wiring.
4. `scripts/test-file.sh` on EventLogFileTests, EventLogTests, EngineDispatchTests, VariantMirrorRecoveryTests, EngineQuitSavesArrangementTests; then the typecheck.

## Prior-art tests

- `EventLogFileTests.swift:89-104` (small cap from `record(1, seq: 1).line().count`, as Issue 01 left it; `names()`), :71-87 (days via `daysAgo`), :20-24 `record(_:at:seq:)` (Issue 01). A written line carries Issue 01's stamped `seq`, so a cap test writes fewer than 10 records (one-digit seq, same line width) and expected records carry their seq: in the gap test record 3 is seq 3 and the gap, numbered by the writer when it makes it, seq 4.
- `EngineDispatchTests.swift:912-934` (normal path, `await engine.terminating?.value`), :936-952 (hung app, `scheduler.advance`); `trustedEngine` :62-74 gains `eventLog:` (default `EventLog(.events)`, as the Engine's) and `flushEventLog:` (default nil). Issue 03 moves these test `EventLog`s to the test subsystem; Issue 05's tests pass its recording sink through `eventLog:`.
- `VariantMirrorRecoveryTests.swift:301-326`: a call held by `withCheckedContinuation { gate = $0 }` (:311) and released at the end; the never-returning flush copies it.

## Defaults taken

- D3 (open at triage): `defaultMaxDayBytes = 10_000_000`. The busiest day seen is 330 KB (work/persistence.md:88); ten capped days fill the 100 MB. No runtime check that cap < total: EventLogFileTests.swift:89-104 sets a total of two lines.
- A day's size is read from its file when the writer first touches that day in a run, then counted. A file already at or over the cap is capped with its line written, so a relaunch adds no second one.
- `log capped`: `<MB>` is the file size then, one decimal, decimal MB (`10.0 MB`) like `defaultMaxTotalBytes`; time of the record that reached the cap; category `events`.
- `log gap`: time of the next good record, category `events`; `<code>` is `(error as NSError).code`; `<time>` the first lost record's `time`, ISO 8601 UTC with ms through Issue 01's shared style. Records dropped at the cap are not counted as lost.
- No `flushEventLog` (every Engine test today) replies at once, as now, so the synchronous `replies == 1` checks (EngineDispatchTests.swift:950, VariantMirrorRecoveryTests.swift:323) hold unchanged.
- A flush cut by the 1 s bound logs `quit flush unfinished at the timeout; terminating` (unified, `termination`), like Engine+Termination.swift:19. `<k>` is the records queued and not written when `finish()` starts. No test reads either line: tests do not read the unified log.
- The gap and capped records the writer makes take the next number from Issue 01's seq counter, so no seq repeats; theirs can be higher than the record they sit beside.
- The spec's quit wait and "a line still queued when koko quits is lost" (`docs/spec/persistence-and-recovery.md:252`) are left to Issue 20, which lists the quit flush, `log gap` and `log capped`.

## Risks

- Worst-case quit becomes about 4 s (3 s + 1 s), as the Issue says.
- A failed `open` throws `CocoaError(.fileWriteUnknown)` (:104), so its gap code is 512, not the errno; Issue 04 owns error shapes.
- Issue 05 routes the `termination` Logger through `EventLog`: the `quit flushed` line must stay unified-only, as the file is closed.
- The file check alone can pass by a race when the writer is quick; the flag set after `finish()` is what proves the wait.

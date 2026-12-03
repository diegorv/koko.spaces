# 02 discovery: a quit waits, for at most 1 s, for the day-file writer

Rewritten at the build from the pre-cut discovery (its gap line, cap, writer seam and `maxDayBytes` are out of scope). No spec.md for the feature; the Issue holds the evidence. Line numbers at fedc8d98 (Issues 01 and 22 landed).

## Files that change

- `Sources/KokoPlatform/EventLogFile/EventLogFile.swift`
  - :29-33 a count of records queued and not yet appended: an `Atomic<Int>` in a small `Sendable` class, so the writer task (started in `init`, before `self` exists) shares it (SW-9). `write` (:64-72) adds 1 inside the `lastSeq` lock before the yield; the writer (:41-45) subtracts 1 after each `append`.
  - :74-78 `finish()` becomes `@discardableResult -> Int`: in the `lastSeq` lock it finishes the stream and reads the count, so no write slips between; it returns that count once the writer is done.
  - :12-20 doc: records still queued at quit are flushed by the quit, for at most 1 s.
- `Sources/KokoPlatform/Engine/Engine+Termination.swift`: `flushTimeout = .seconds(1)`. `replyToTermination` (:34-40) cancels the 3 s timeout; with no flush it replies as today. With one, the first call starts the flush task and schedules the 1 s bound on `scheduler`; a later call (a quit ending after the timeout) does nothing. Whichever ends first replies, once. Lines go to `EventLog(.termination)` with no file (unified only): `quit flushed <k> records in <ms> ms` (ms from `scheduler.now`) and `quit flush unfinished after 1 s; terminating`. Comment :8-12.
- `Sources/KokoPlatform/Engine/Engine.swift`: init param `flushEventLog: (@MainActor () async -> Int)? = nil` after `eventLog` (:217), stored beside :84; the flush task (`package internal(set)`, so tests await it) and its bound beside :140-144; init doc :199-204.
- `Sources/KokoSpaces/KokoSpacesApp.swift:65-75`: pass `flushEventLog: { await eventLogFile.finish() }`; the closure keeps the file alive. `AppDelegate.swift` unchanged.
- Docs, lines moved since the Issue, found by text: `docs/spec/persistence-and-recovery.md:257` ("a line still queued when koko quits is lost", "Nothing flushes the queue at quit"), `:53` (logout, "after three seconds"); `docs/spec/menu-bar-and-login.md:166` ("waits up to 3 s").

## Plan (each test seen failing first)

1. `EventLogFileTests`: `finish` returns the records still queued when it was called. A `now` closure that blocks on its second call (the second new day's prune) holds the writer after record 2's write; record 3 is then queued and `finish` returns 2, with all 3 in the file. A task releases the writer after a short sleep, after `finish` has read the count.
2. `EngineDispatchTests`, MARK Quit and logout: (a) a temp-folder `EventLogFile` through `launchedEngine(loggingTo:flushEventLog:)`; the flush sets a flag after `finish()`; the reply reads the flag and the file: the quit record is there and the flag is set. (b) a flush held by `withCheckedContinuation` (pattern of `VariantMirrorRecoveryTests.swift:301-326`): after the quit, 1 s minus 1 ms gives 0 replies, 1 ms more gives 1; released, still 1. (c) one app hung plus the held flush: 3 s gives 0 replies, 1 s minus 1 ms more 0, 1 ms more 1.
3. Engine and wiring, then docs. Targeted checks: EventLogFileTests, EngineDispatchTests, EngineQuitSavesArrangementTests, VariantMirrorRecoveryTests, EventLogTests, typecheck.

## Defaults taken

- `<k>` is the records queued and not yet appended when `finish()` starts; a record dropped on a failed append counts as done.
- A flush that ends after its bound already replied logs nothing: the reply is given and the process is exiting.
- No flush wired (every existing Engine test) replies at once, so the synchronous `replies == 1` checks hold.

## Risks

- Worst-case quit about 4 s (3 s + 1 s), as the Issue says.
- Not checked: how AppKit's exit races the writer after a bound cut; whether the nightly updater quits through `applicationShouldTerminate`.

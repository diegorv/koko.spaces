# 01 discovery: seq and millisecond time on every record, a launch record, an honest `koko log`

> **Triage note, 2026-12-02.** Written before Issue 01 was cut and before Issue 22. Out of scope now: the launch line and its `EventLogLine.launch`, the `LiveSettingsFile` outcome (steps 3 and 4), and the `--json` encode-failure count. Issue 22 already adds the `private` field and new categories to `EventLogRecord` and moves the `koko log` docs; re-check every line number. Use a non-binary fixture such as `.482`, not `.125`, and round half-up at encode (see the Issue).

No spec.md for this feature; the Issue holds the evidence, report.md 2.1, 4.3 and P1-05/P1-06 the background. Line numbers checked at a21ede88 (`Sources/`, `Tests/` and `e2e/` unchanged since the audit's 62443f28). First Issue of the run: no earlier Issue is assumed.

## Files that change

- `Sources/KokoCore/EventLog/EventLogRecord.swift`:
  - `Category` (:10-13) and `Level` (:17-21) gain `unknown(String)`. A hand-written `init?(rawValue:)` knows only the named cases, so `CommandParser.swift:502` and `--category` are unchanged. `rawValue` gives the kept text, and a custom `Codable` maps any other string to `unknown`. `CaseIterable` goes; nothing uses it.
  - The record gains `seq: Int?`, an init parameter defaulting to nil (optional, so old lines decode).
  - `line()` (:36-43) encodes the time through `.custom` with `Date.ISO8601FormatStyle(includingFractionalSeconds: true)`, one static style shared with `koko log`. The `.iso8601` decoder stays.
  - `records(in:)` (:45-51) becomes `decoded(from:) -> (records:, unreadable: Int)`. `records(in:)` returns its `.records`, so its six test callers and Issue 03's sink keep it.
- New `Sources/KokoCore/EventLog/EventLogDayFile.swift`: `name: String`, `contents: Result<Data, any Error>`. Foundation only (SW-14, ADR-0002).
- `Sources/KokoPlatform/EventLogFile/EventLogFile.swift`:
  - A `Mutex<Int>` next number (SW-9). `write` (:57-60) stamps `seq` and yields inside the lock, so seq order is queue order across threads. The doc at :5-17 says so.
  - New `readDayFiles(folder:) throws -> [EventLogDayFile]?`: throws only when the folder cannot be listed, nil with no day file, each file read on its own. `read(folder:)` (:70-75) stays for the tests that read back what they wrote.
- `Sources/KokoCore/ReadModel/KokoCommand.swift`:
  - `readEventLog` (:32, doc :22-24) and `log`'s `read` (:197) become `() throws -> [EventLogDayFile]?`.
  - `log` (:196-223) decodes each readable file apart, so a torn last line no longer takes the next file's first line with it. It prints `koko: warning: cannot read <name>: <reason>` for each unreadable file, and fails with `cannot_read_event_log` only when the folder throws or no file can be read.
  - It sums the undecodable lines and the `--json` encode failures (:216) into `koko: skipped <n> unreadable lines`, and prints the time with milliseconds (:218).
- `Sources/KokoCLI/KokoCLI.swift:32` passes `EventLogFile.readDayFiles(folder:)`. `Sources/KokoCore/ReadModel/KokoCommandHelp.swift:132` becomes "Exit 1 when no day file exists or none can be read."
- `Sources/KokoPlatform/Settings/LiveSettingsFile.swift:43-86, 142`: `SettingsLoadOutcome` (raw values `ok`, `new`, `set-aside`) and `loadReportingOutcome(readingDefaults:)`. `load` returns its `.settings`, so its 23 test callers are unchanged (as `SettingsCodec.decodeReportingHotkeys` does).
- `Sources/KokoPlatform/Engine/EventLogLine.swift`: `launch(pid:version:bundled:macOS:boot:settings:)`.
- `Sources/KokoSpaces/KokoSpacesApp.swift`: `eventLog.log(EventLogLine.launch(…))` goes after the settings load (:41-44) and before the Engine (:56). `AppVersion` (:88) and `BootSessionReader.current()` (:58) move into lets above it. Nothing writes to the file before that point, so the launch record gets seq 1.

## Plan (tests first, each seen failing, then the code)

1. `Tests/KokoCoreTests/EventLogRecordTests.swift`, `EventLogRecordTests`. The times at :18 and :29 become `.000Z`. New tests: `a record with seq and a millisecond time round-trips` (`"seq":7`, `"time":"2026-11-27T10:15:31.125Z"`), `a line from an older file, whole seconds and no seq, still decodes`, `an unknown category and level decode with their text and encode unchanged`, and `a file's undecodable lines are counted`.
2. `Tests/KokoPlatformTests/EventLogFileTests.swift`, `EventLogFileTests`:
   - `each record gets the next seq in the order it is queued, also from two tasks at once`: two task-group children write 100 records each, and the records read back carry seq 1...200 in file order.
   - `reading the day files names one it cannot read and keeps the others` (one file at mode 0o000).
   - The `record` helper (:20-24) gains `seq: Int? = nil`. The existing whole-record expectations (:53, :68, :84-86, :102) gain the stamped seq. :86 `!records.contains(old)` becomes a text check, so it cannot pass vacuously.
   - The size-cap test's `lineLength` (:91) comes from `record(1, seq: 1)`: seq 1-3 are the same width. If it is left without seq, every stamped line is 8 bytes (`"seq":N,`) longer than the cap assumes, prune keeps only [newest], and :102-103 fail.
3. `Tests/KokoPlatformTests/LiveSettingsFileTests.swift`, `LiveSettingsFileTests`: `loading reports ok for a decoded file, new for a missing one and set-aside for an unreadable one`.
4. `Tests/KokoPlatformTests/EventLogLineTests.swift`, `EventLogLineTests`: a `@Test(arguments:)` over the three outcomes, `the launch line names pid, version, build, commit, bundled, macOS, boot and the settings outcome`, and `an unbundled build's launch line says unknown and bundled n, and an unread boot is 0`.
5. `Tests/KokoCoreTests/KokoCommandTests.swift`, `KokoCommandTests`:
   - `runLog` (:799-808) wraps its bytes in one day file. The expected times at :815-817, :829, :838-839 and :849 gain `.000`. `CommandParserTests.swift:1126` already refuses `--category pointer`.
   - New tests: `log prints a record of an unknown category and level, and --json keeps their text`; `log --json carries seq and the millisecond time`; `log prints the readable day files, counts a torn line and names the unreadable file` (stderr has `koko: skipped 1 unreadable lines` and the file's name, status 0); `log with no readable day file exits 1 with cannot_read_event_log`.
6. Write the code in the order of "Files that change". Then run `swift build --build-tests && scripts/lint.sh`, and `scripts/test-file.sh` on each of the five test files.

## Prior-art tests

- `EventLogRecordTests.swift:9-40` (line shape, torn line); `KokoCommandTests.swift:782-808` (fixture, `runLog`) and `:875-900` (unreadable log); `EventLogFileTests.swift:45-69` (temporary folder, write, `finish`, read back).
- `LiveCommandSocketTests.swift:91-97` (task group); `LiveSettingsFileTests.swift:32-58, 340-356` (missing file, file set aside); `EventLogLineTests.swift:22-31` (line text).

## Defaults taken

- `seq` belongs to the `EventLogFile`, one per app run, shared by `events` and `socket`, from 1. Only `--json` shows it; the text lines do not (the Issue's own assumption).
- `bundled` is `Bundle.main.bundleIdentifier != nil`, the test `KokoSpacesMain.swift:12` makes, whatever version keys exist. A missing version, build or commit prints `unknown`. `boot <id8>` is the first 8 lowercase hex digits of `BootSessionID.rawValue` (the uuid's first 4 bytes), or `0` when it is 0. `macOS` is `operatingSystemVersion` as major.minor.patch.
- `settings`:
  - `ok` for a decoded file, including one whose hotkeys or variants were replaced;
  - `new` for a missing file, even if writing the defaults fails;
  - `set-aside` whenever `setAside` runs, even if the move fails (its `settings not set aside` line says so).
- The unknown-value fixtures (step 1 and step 5) use category `future` and level `trace`. Issue 05 adds the 19 Logger categories (`pointer`, `effects`, …) and Issue 06 the levels `info` and `debug`, which would turn such a fixture into a named case and break these tests.
- `state` is left out, as the Issue says (P1-29, Issue 14). The `app` Logger's `launched` line (:111) is unchanged.
- `n` counts undecodable non-empty lines in every readable file, before `--category` and `--last`, plus the `--json` encode failures among the printed records. When every file fails, the per-file warnings print, then the existing `cannot read <path>: <first reason>`. An empty file list counts as nil (`no_event_log`).
- D-decisions: none are needed (report section 8). D1 (Issue 21) and D2 (Issue 06) later add to this record.

## Risks

- The `ISO8601FormatStyle` initializer, and whether it rounds or truncates the milliseconds, come from memory. A time like .482 may print .481, so fixtures use exact binary fractions (.125). The round-trip test confirms the API.
- The launch line sits in the app target, which has no tests. It is checked only by reading, plus a live `koko log --json --last 3` after a relaunch (not done here). No fixture makes `line()` throw, so the encode-failure count is also checked by reading only. A root test runner would read the 0o000 file.
- Issue 02 changes `EventLogFile` again (finish, gap, cap), and Issue 06 decides whether the debug tier shares the counter. The `docs/spec/cli.md` and SW-28 text belongs to Issue 20.

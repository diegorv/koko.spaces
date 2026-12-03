# 01 discovery: seq and millisecond time on every record, an honest `koko log`

Rewritten at d619a392 (after Issues 22-26) from the pre-triage draft. Out of scope, per the triage: the launch line (Issue 22 writes it, `KokoSpacesApp.swift:36-43`, the first write on the file), the `LiveSettingsFile` outcome and the `--json` encode-failure count. No spec.md for this feature; the Issue holds the evidence.

## Files that change

- `Sources/KokoCore/EventLog/EventLogRecord.swift`:
  - `Category` (:11-27) and `Level` (:31-35) gain `unknown(String)`, with a hand-written `rawValue`, `init?(rawValue:)` that knows only the named cases (so `CommandParser.swift:505` and `--category` are unchanged), a hand-written `allCases` of the named cases (`CommandParserTests.swift:1128` uses it), and `Codable` that maps any other text to `unknown`.
  - `seq: Int?` (optional: old lines decode), an init parameter defaulting to nil, coding key `seq`.
  - `line()` (:61-66) encodes the time with a `.custom` strategy through one `static func timeText(_:)`: milliseconds by integer math, `floor(t * 1000 + 0.5)`, so a decoded `.482` re-encodes as `.482`. `koko log` prints the same text.
  - `records(in:)` (:70-74) stays for its test callers; a new `decoded(from:) -> (records:, unreadable:)` counts the non-empty lines that do not decode.
- New `Sources/KokoCore/EventLog/EventLogDayFile.swift`: `name`, `contents: Result<Data, any Error>`.
- `Sources/KokoPlatform/EventLogFile/EventLogFile.swift`: a `Mutex<Int>` (SW-9) last seq; `write` (:58-60) stamps the next seq and yields inside the lock, so seq order is queue order across threads. New `readDayFiles(folder:) throws -> [EventLogDayFile]?`: nil with no folder or no day file, each file read on its own. `read(folder:)` (:70-75) stays for the tests.
- `Sources/KokoCore/ReadModel/KokoCommand.swift`: `readEventLog` (:32, doc :22-24) and `log` (:200-235) take `[EventLogDayFile]?`; each readable file decoded apart (a torn last line no longer eats the next file's first line); `koko: warning: cannot read <name>: <reason>` per unreadable file; `koko: skipped <n> unreadable lines` when n > 0; exit 1 with `cannot_read_event_log` only when the reader throws or no file can be read; the private-stripping copy (:223) keeps `seq`; the text time is `timeText`.
- `Sources/KokoCLI/KokoCLI.swift:32` passes `readDayFiles`. `KokoCommandHelp.swift:119-143` exit text and the time.
- Docs: `docs/spec/cli.md:13, :80, :82, :716`, `docs/spec/persistence-and-recovery.md:252`.

## Plan (tests first, each seen failing)

1. `Tests/KokoCoreTests/EventLogRecordTests.swift`: expected times at :18, :29, :41 gain `.000`; new: `.482` with `seq` round-trips byte for byte; an older whole-second line without seq decodes (exists at :55, add the record from a decode+re-encode check); unknown category `future` and level `trace` keep their text and re-encode unchanged; undecodable lines are counted.
2. `Tests/KokoPlatformTests/EventLogFileTests.swift`: `record` helper (:20-24) gains `seq:`; the whole-record expectations (:53, :68, :85-86, :102) carry the stamped seq; the size-cap `lineLength` (:91) is from `record(1, seq: 1)`. New: seq 1...200 over two tasks writing 100 each; `readDayFiles` names a 0o000 file and keeps the others.
3. `Tests/KokoCoreTests/KokoCommandTests.swift`: `runLog` (:802-810) wraps the bytes in one day file; expected times gain `.000` (fixture times are whole seconds), plus a fixture record at `.482`. New: unknown category/level printed and kept by `--json`; `--json` shows `seq`, text lines do not; torn line + unreadable file → good records, stderr `skipped 1 unreadable lines` and the name, exit 0; only unreadable files → exit 1 `cannot_read_event_log`. The two throwing-reader tests (:916-941) keep their shape.

## Prior art

`EventLogFileTests.swift:45-69` (temp folder, write, `finish`, read back); `LiveCommandSocketTests.swift` task groups; `KokoCommandTests.swift:782-941` (fixture, `runLog`, unreadable reader).

## Defaults taken

- `seq` belongs to the `EventLogFile`: one counter per file object, so per run, shared by every category, from 1.
- Unknown-value fixtures use category `future` and level `trace` (Issue 06 may add `info`/`debug`).
- n counts undecodable non-empty lines across the readable files, before `--category` and `--last`.
- All files unreadable: the per-file warnings print, then `koko: cannot read <folder>: <first file's reason>`, exit 1. An empty list is `no_event_log`, as nil is.
- The `--json` encode failure stays silent (cut at triage).

## Risks

- Whether the `.iso8601` decoder reads fractional seconds is the Issue's claim; the round-trip test checks it, and a custom decode follows if not.
- A 0o000 file is readable by root; tests run as the user.
- Issue 02 changes `EventLogFile` again; Issue 06 decides whether a debug tier shares the counter.

# Discovery: Issue 04, koko keeps its own event log file and `koko log` reads it

Read: the Issue, `spec.md`, `docs/swift.md` (SW-3, SW-9, SW-11, SW-14, SW-16, SW-28, SW-32, SW-35, SW-45), the work folders of Issues 02 and 03 (the `.notice`/`.debug` levels and `CommandLogLine.Line` are reused as they are). No GLOSSARY entry or ADR changes.

## Files that change

- `Sources/KokoCore/EventLog/EventLogRecord.swift` (new): `{time, category, level, text}` Codable, the pure line encoder (sorted keys, ISO 8601, one line) and decoder. In KokoCore, not KokoPlatform, because `koko log` (KokoCommand, KokoCore) decodes it and KokoCore cannot import KokoPlatform.
- `Sources/KokoPlatform/EventLogFile/EventLogFile.swift` (new): `events.jsonl` in the bundle id's Application Support folder; `write` yields to one AsyncStream, one stored writer task appends off the caller (`@concurrent`, SW-45); creates the file 0600; rotates to `.1` when the next line would pass 5 MB (5 000 000 bytes); static `read(at:)` gives `.1` then the current file for the CLI.
- `Sources/KokoPlatform/EventLogFile/EventLog.swift` (new): one category's funnel: the unified-log line (public part, private part after a separator) and, with a file, the public part as a record. Maps `.default` → `notice`, `.error`, `.fault`; `.info`/`.debug` are not written.
- Call sites (inject an `EventLog` through the init, SW-16; default has no file, so tests write nothing): `Engine.swift:184,216,414` (processed; passes it to `EffectDispatcher.swift:65,128,133`), `LiveHUD.swift:24,50`, `HotkeyService.swift:53,137`, `AppDelegate.swift:43` (static, set by the root like `AppDelegate.engine`), `LiveCommandSocketServer.swift:45,244-310` (drop, handled, mismatch). `EventLogLine.logger` goes away (orphaned).
- `Sources/KokoSpaces/KokoSpacesApp.swift:27-97`: builds the one `EventLogFile` and the two `EventLog`s.
- `CommandParser.swift:29-34,73-85`: `Offline.log(last:category:json:)`, `parseLog`. `CommandRequest.swift` does not change (the log is offline).
- `KokoCommand.swift:22-44`: `readEventLog`, `eventLogPath` (defaulted, so the 16 existing call sites stay), `log(...)`. `KokoCLI.swift`: passes the reader.
- `KokoCommandHelp.swift:30,84`: `log` page in Inspect.
- `docs/spec/persistence-and-recovery.md:232-248`, `docs/spec/cli.md:12,60-66,728`, `skills/koko/SKILL.md:112-118`.

## Plan

1. Red then green: `Tests/KokoCoreTests/EventLogRecordTests.swift` (expected JSON literal; decode skips a broken line).
2. `Tests/KokoPlatformTests/EventLogFileTests.swift`: rotation at a small cap leaves only the file and `.1`, mode 0600; `EventLog` with a HUD line and a socket line with names writes only the public text; `.debug` writes nothing. Temp folder per test.
3. `KokoCommandTests`: `koko log --last 3` with an injected reader prints the last three; `--category`, `--json`, no file. `CommandParserTests`: flags and usage errors. `KokoCommandHelpTests`: add `log` to the list.
4. Wire call sites, docs, skill; targeted checks.

## Defaults taken

- Text output: `<time> <category> <level> <text>` per record. `--json`: each record as its file line. No `--last`: every record. Undecodable lines (a torn last line) are skipped.
- No file at all (neither file): exit 1, `koko: no event log at <path>; koko has not written one yet`, like `state`.
- Time is UTC ISO 8601 to the second (`JSONEncoder.iso8601`).
- Only the lines `EventLogLine`/`CommandLogLine` build go to the file, not the socket's lifecycle lines (`listening`) nor other categories.
- SW-35 (schemaVersion) and SW-33 (atomic write) do not fit an append-only JSONL log; each record is self-describing.
- Lines yielded but not yet written when koko quits can be lost; no flush at termination.

## Risks

- The overview's 60-line cap in `KokoCommandHelpTests` (52 now, one more line).
- `bun install --frozen-lockfile` fails on main (Issues 02/03); no e2e file changes here.

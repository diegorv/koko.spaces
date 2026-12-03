# 22 discovery: Engine and root loggers into the day file, the private field, the launch record

No `spec.md` in the feature folder; the Issue and `README.md` hold the decisions. Lines at 9dddfbae; the Issue's file:line references hold (Sources unchanged since the audit). `work/05` and `work/01` were read as notes only: no D8 sink, no `seq`, no open `Category`, no `ErrorLogText`, no quit flush here.

## Files that change

- `Sources/KokoCore/EventLog/EventLogRecord.swift:10-34`: `Category` gains `effects trust termination runtime-state bar-snapshot variant-recovery observing app url settings hotkeys mouse-tap pointer`; an optional `privatePart` coded as key `private` (synthesized `encodeIfPresent`, so no key when nil; an old line decodes).
- `Sources/KokoPlatform/EventLogFile/EventLog.swift:15-35`: the record gets `privatePart`; `with(_ category:)` keeps the file; `logError(_:_:)` writes `<message>: <type> <code>` public, the error private, at `.error` (the shape of `EffectDispatcher.swift:287`, `Engine+RuntimeState.swift:138`, `LiveSettingsFile.swift:170`).
- `CommandParser.swift:39, 480-507, 966-983`: `--private` (`acceptsPrivate`, so any other command gives `unknown option for <cmd>: --private`); the `--category` refusal becomes `log --category needs a category koko writes: <x>`. `KokoCommand.swift:49, 196-221`: plain `| <private>` and `--json` key only with `--private`. `KokoCommandHelp.swift:121-133`.
- Routed (each `Logger` removed, unified text kept; a private value at the end of a line goes to `private:` with separator `" "`):
  - `EffectDispatcher.swift:26, 76-80, 139-141, 233, 287`: `eventLog.with(.effects)`; a `cappedWindows` set, reported once, cleared when the window's `reparkTimes` drop below the limit.
  - `Engine.swift:189, 216-220, 509`: `eventLog.with(.observing)`; `windowsReportedAtParkPoint` = the last observation's list, so a window is reported again only after an observation that does not list it.
  - `Engine+Trust.swift:8-28`, `Engine+Termination.swift:9-34` (`:33` public `quit saved the arrangement`, private `of <combination> in profile <profile>`), `Engine+RuntimeState.swift:10-11, 138-144`, `Engine+VariantRecovery.swift:35-64` (`:63` public `Variant recovery copies:`, private `<path>.<detail>`, so the rendered text is unchanged).
  - `LiveCommandSocketServer.swift:21` and its 12 sites through `requestLog`; `send` takes `log:`. Path and `strerror` text private.
  - `LiveSettingsFile.swift:16, 63-82, 170`, `CarbonHotkeyRegistry.swift:15, 57, 90`, `LiveMouseTap.swift:19, 58`, `PointerService.swift:34, 99`: an `eventLog:` init parameter defaulting to a file-less `EventLog(<category>)`.
  - `AppDelegate.swift:16, 34, 38`: `Self.engine?.eventLog.with(.url)` (file-less `EventLog(.url)` before the Engine is set); the URL private.
  - `KokoSpacesApp.swift:13, 30-111, 122`: an `appLog` built from `eventLogFile`; the launch record right after `:34`, before the settings load; `BootSessionReader.current()` and `AppVersion` read first and reused.
- `EventLogLine.swift`: `launch(pid:version:macOS:boot:)`.
- Docs: `docs/swift.md:80`, `docs/spec/persistence-and-recovery.md:252-254`, `docs/spec/cli.md:13, 76-80`, `skills/koko/SKILL.md:121-131`.

## Plan (tests first, each seen failing)

1. `EventLogRecordTests`: with and without `private`, an old line. `EventLogTests`: `:22` pins `private`; `with(_:)` writes to the same file; every new category round-trips. Then record + `EventLog`.
2. `CommandParserTests` (`--private` parses, combines, usage error elsewhere, new categories accepted), `KokoCommandTests` (hidden, printed, `--json` key). Then parser and command.
3. `EngineDispatchTests`: failing restore → one `.error` `effects` record with prefix and summary; re-park cap and park point once per window (file-backed, default closures). `EngineTrustTests`: grant and revocation reach the file. `LiveCommandSocketTests:200` pins `private`. Then the routing.
4. `EventLogLineTests`: the launch line with full and with nil `AppVersion`. Then the root.
5. Docs; targeted checks.

## Prior art

`EventLogTests.swift:8-20` (temp-folder file read back), `EngineDispatchTests.swift:62-74, 532-569, 705-721`, `KokoCommandTests.swift:784-852`, `CommandParserTests.swift:1104-1131`.

## Defaults taken

- `bundled y` when any `AppVersion` field is set; macOS as `major.minor.patch`; boot as the raw `Int64`.
- The `:82` hotkey reason stays public (key names from code, not error text); `:63/:68` decoding errors go private.
- The `:233` pointer `.debug` line goes through `effects` at `.debug`, so it stays out of the file.

## Risks

- A window reported at its park point is reported again after a scan that skips it (being moved, app unread, locked session).
- The quit-timeout line may not reach the file (no quit flush; Issue 02).
- `E2E: quick` is not run by this step.

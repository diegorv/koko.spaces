# 21: The day files keep a line's private part in its own field, and only `koko log --private` prints it

**Status:** wontfix
**Blocked by:** 01

**What to build:** When an `EventLog` line has a private part, its day-file record keeps it in a `private` field next to `text`, which stays the public part. `koko log` prints the private part only with `--private`, plain and `--json` alike. The unified log is unchanged: the private part stays `privacy: .private` there.

Source: logging audit 2026-12-02 ([report](../report.md), section 7, D1). Section 8 placed D1 in no Issue.
Decisions: D1 (the private part reaches the day file in a separate field, printed only with `koko log --private`; SW-28 gets an amendment): decided by the owner on 2026-12-02.

## Problem and evidence

Most of the reasons a bug report needs are in the private part, and the day files drop it:

- `EventLog.log` writes the private part to the unified log only (`Sources/KokoPlatform/EventLogFile/EventLog.swift:26-29`). The record gets `text: publicPart` (`:34`).
- `EventLogRecord` has no field for it (`Sources/KokoCore/EventLog/EventLogRecord.swift:23-27`).
- What is lost today, from the report (section 2.3, L3): the HUD text (`LiveHUD.swift:52`, which carries "No workspace 4" and the zone-size report), the selectors and names a CLI request typed, and a refusal's message and choices (`CommandLogLine.handled`, the part after ` | `). The unified store keeps them about 10 h, and only with private data enabled on the Mac.
- The Issues that route more lines into the file (05, 07, 12, 14, 15) give names, titles and bundle ids as private parts. Without this Issue those parts never reach the file either.

The files are already created with mode 0600 (`EventLogFile.swift`, `open(..., 0o600)`). The folder `~/Library/Application Support/dev.diegorv.koko-spaces` is 0755 on the owner's Mac, so the file mode is what keeps other users out. `state.json` in the same folder already holds window titles.

The report recommended landing this after Issue 05. Nothing here needs 05. Landing it first means every line 05 and later Issues route keeps its private part from the start, so this Issue waits only on 01, which changes the same record.

## Acceptance criteria

- [ ] `EventLogRecord` gains an optional `private` field. A record with no private part encodes without the key, and a record written before this Issue still decodes.
- [ ] `EventLog.log` with a private part writes it to the record's `private` field. `text` stays the public part alone, so the public text of every existing line is byte-identical.
- [ ] The debug tier (Issue 06) records keep the private part the same way, if 06 lands first; otherwise 06 picks it up.
- [ ] `koko log` without `--private` prints exactly what it prints today, plain and `--json`. With `--json`, the `private` key is left out.
- [ ] `koko log --private` prints `<time> <category> <level> <text> | <private>` for a record with a private part, and `--private --json` keeps the `private` key. `--private` combines with `--last` and `--category`, and is a usage error on any other command.
- [ ] The day files stay mode 0600 (the existing `EventLogFileTests` mode test still passes).
- [ ] `docs/swift.md` SW-28 says the private part also goes to koko's own 0600 day files and is printed only by `koko log --private`. `docs/spec/persistence-and-recovery.md` "Event log" (`:252`, "the line's public part only") and `docs/spec/cli.md` "koko log" describe the field and the flag.
- [ ] Tests, written first and seen failing:
  - `EventLogRecordTests`: a record with and without `private`, and an old line without the key.
  - `EventLogTests`: `a HUD line and a socket line with names write only their public text` (`Tests/KokoPlatformTests/EventLogTests.swift:22`) becomes a test that the public text is unchanged and the private part is in `private`. The behavior it pins changes by the owner's decision D1.
  - `LiveCommandSocketTests`: `a request with names writes only its public part to the event log file` (`Tests/KokoPlatformTests/LiveCommandSocketTests.swift:200`) changes the same way.
  - `KokoCommandTests`: `log` without `--private` hides it, `log --private` prints it, `log --private --json` keeps the key; `CommandParserTests`: `--private` on another command is a usage error.

## Comments

- 2026-12-02: Filed from the logging audit at 62443f28, for the owner's decision D1. Line numbers are at that commit. Issue 20 carries the rest of the SW-28 amendment (the named exceptions D5 and D11).
- 2026-12-02: Replaced by Issue 22, the MVP cut ([ranking](../work/mvp-ranking/ranking.md)), which carries this Issue's criteria whole. The owner's decision D1 stands.

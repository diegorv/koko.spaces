# 01: Every day-file record has a sequence number and a millisecond time, each run starts with a launch record, and `koko log` reports what it could not read

**Status:** needs-triage
**Blocked by:** none

**What to build:** Each record in the day files gets a per-run sequence number (`seq`) and a time with milliseconds. koko writes `launch pid …` as the first record of every run, so a reader can tell runs apart. `koko log` keeps categories and levels it does not know instead of skipping the line, says on stderr how many lines it could not read, and still prints the other day files when one cannot be read.

Source: logging audit 2026-12-02 ([report](../report.md), section 8, Issue 01)

## Problem and evidence

| ID | Where | Silent or broken today | Proposed line or fix | Reaches the file | Volume |
|---|---|---|---|---|---|
| P1-05 | `Sources/KokoCore/EventLog/EventLogRecord.swift:38-43`; `Sources/KokoSpaces/KokoSpacesApp.swift:33-34, 111` | A record has no run identity and its time is whole seconds. 3,062 of 4,850 records (63 %) share their second with another, up to 9 in one second. A mouse-up and a late resize 51 ms and 70 ms apart (`.scratch/e2e-zones-drag/issues/02-a-drag-kh-gives-up-on-still-lands-when-the-window-resizes-late.md`) could not be ordered from the file | Category `events`, notice, public text only: `launch pid <p> version <v> build <b> commit <c> bundled <y/n> macOS <v> boot <id8> settings <ok/new/set-aside>`. `seq` on every record. Time with milliseconds | yes, through `EventLog(.events, file:)` | 1 per run |
| P1-06 | `EventLogRecord.swift:10-21, 47-51`; `Sources/KokoCore/ReadModel/KokoCommand.swift:196-223`; `Sources/KokoPlatform/EventLogFile/EventLogFile.swift:70-75` | `Category` has two cases and `Level` three, so `records(in:)` skips a line with any other value without a word. An older `koko` hides every record a newer koko adds. A record whose `--json` encode fails is dropped (`try? record.line() … ?? ""`, :215-216). One unreadable day file fails the whole command (`EventLogFile.read` throws at :73, `KokoCommand` returns `cannot_read_event_log` at :205-207) | Open enums that keep the raw name. stderr: `koko: skipped <n> unreadable lines`. A warning per unreadable file | n/a | n/a |

Notes on the line and the fields:
- The launch line starts with `launch pid`, which none of the e2e oracle's four shapes matches (`e2e/src/oracles/events.ts:38-41`), so the oracle files it as `other`. The `#<n> launched` line is not touched, and the scenarios' `/^#\d+ launched\b/` does not match it (`e2e/scenarios/fixtures.ts:443-444`).
- The `.iso8601` decoder already reads fractional seconds (the audit checked it with a Swift snippet on this Mac), so a new reader reads old files, and an older `koko` reads new times. Only the encoder drops the fraction.
- `settings <ok/new/set-aside>` needs the outcome of `LiveSettingsFile.load` (`Sources/KokoPlatform/Settings/LiveSettingsFile.swift:43-86`), which returns only `UserSettings` today. Its three outcomes are the decoded file, the missing file replaced by defaults (:47-53) and the unreadable file set aside (`setAside`, :142).
- Section 8 also lists `state <ok/missing/set-aside>` in the line. The Engine reads state.json only after Accessibility is trusted (`Engine+Launch.swift:23-30`, `readRuntimeState` in `Engine+RuntimeState.swift:16-29`), later than the first record of the run. This Issue leaves the `state` field out. The state outcome is the `state.json loaded / missing / set aside` line of P1-29, in Issue 14.
- `koko log` reads through `readEventLog: () throws -> Data?` (`Sources/KokoCLI/KokoCLI.swift:32`), which cannot carry a per-file failure. `--category` accepts only the names `Category(rawValue:)` knows (`Sources/KokoCore/Command/CommandParser.swift:480-507`).

## Acceptance criteria

- [ ] Every record written has `seq`: 1 for the first record of a run, then one more per record, in the order the records are queued, with no repeat when the main actor and the socket accept thread write at once.
- [ ] The record's time is ISO 8601 in UTC with milliseconds, for example `2026-11-27T10:15:31.482Z`. A record from an older file (whole seconds, no `seq`) still decodes.
- [ ] The first record of a run is `launch pid <p> version <v> build <b> commit <c> bundled <y/n> macOS <v> boot <id8> settings <ok/new/set-aside>`, category `events`, level notice, every field public. `boot <id8>` is the boot session id shortened to 8 characters, `0` when `BootSessionReader` cannot read it. Version, build or commit that the bundle does not give print `unknown`, and `bundled` is `n`.
- [ ] `Category` and `Level` decode a value they do not know and keep its text. `koko log` prints such a record, and `koko log --json` prints it with the same category and level text. `--category` still accepts only names koko writes.
- [ ] `koko log` prints `koko: skipped <n> unreadable lines` to stderr when n is above 0 and prints nothing about it when n is 0. A record whose `--json` encode fails counts in n. The exit status is unchanged.
- [ ] When one day file cannot be read, `koko log` prints the records of the others, warns on stderr and names the file, and exits 0. When no day file can be read, it still exits 1 with `cannot_read_event_log`.
- [ ] `koko log` shows the time with milliseconds, and `--json` carries `seq` and the millisecond time. (Assumed: section 8 asks for the fields in the record, not for how the reader prints them.)
- [ ] Tests, written first and seen failing:
  - [ ] `EventLogRecord` round-trip with fractional seconds, in `EventLogRecordTests`;
  - [ ] decoding an unknown category and an unknown level keeps their text and re-encodes them unchanged;
  - [ ] `seq` over several writes, including writes from two tasks;
  - [ ] the launch line built from fixture inputs: a bundled build, an unbundled build with no version keys, each `settings` outcome;
  - [ ] `koko log` over a folder with a torn line and an unreadable file: the good records are printed, stderr has `skipped 1 unreadable lines` and the file's name, the exit status is 0. A folder with only unreadable files exits 1.

## Comments

- 2026-12-02: Filed from the logging audit at 62443f28. Line numbers are at that commit. Not reproduced live.
- 2026-12-02: Section 8 gives this Issue no `E2E:` line, but the launch record is a new line in category `events`, which the oracle streams. The line matches none of the oracle's shapes, so no scenario should change; triage can add `E2E: quick` if it wants a live check. The `koko log` and record changes have no display dependence, and nothing was checked on several displays.
- 2026-12-02: P1-05's launch record, without the `settings` field, moved to Issue 22, the MVP cut ([ranking](../work/mvp-ranking/ranking.md)). `seq`, milliseconds, the open enums and the per-file reader stay here. Notes from the review ([validate-01-02-21](../work/mvp-ranking/validate-01-02-21.md)); the reviewer measured these and I did not re-check them:
  - the drag lines cited as evidence are `.debug` and never reached the file;
  - formatting milliseconds by truncation printed 496 of 1,000 values 1 ms early, so round half-up;
  - the `--json` encode-failure count guards a path that does not fail in practice.

# 01: Every day-file record has a sequence number and a millisecond time, and `koko log` reports what it could not read

**Status:** resolved
**Blocked by:** 22

**What to build:**
- **`seq`.** Each record in the day files gets a per-run sequence number, from 1, in the order the records are queued.
- **Milliseconds.** The record's time carries milliseconds, rounded half-up when it is encoded, and `koko log` prints them.
- **An honest `koko log`.** It keeps categories and levels it does not know instead of skipping the line, says on stderr how many lines it could not read, and still prints the other day files when one cannot be read.

Source: logging audit 2026-12-02 ([report](../report.md), section 8, Issue 01). Cut at triage on 2026-12-02 after the MVP review ([validate-01-02-21](../work/mvp-ranking/validate-01-02-21.md); [ranking](../work/mvp-ranking/ranking.md), section 8). The launch record is Issue 22's.

## Problem and evidence

| ID | Where | Silent or broken today | Fix | Volume |
|---|---|---|---|---|
| P1-05 | `Sources/KokoCore/EventLog/EventLogRecord.swift:38-43` | The time is whole seconds: 3,234 of 5,281 records (61 %) share their second with another, up to 9 in one second. Within one file the order is the write order, but nothing lines a record up with a crash report, kh or `log stream`, and a hole left by a lost write cannot be seen | `seq` on every record, and the time with milliseconds | +about 14 B per record |
| P1-06 | `EventLogRecord.swift:10-21, 47-51`; `Sources/KokoCore/ReadModel/KokoCommand.swift:196-223`; `Sources/KokoPlatform/EventLogFile/EventLogFile.swift:70-75` | `Category` and `Level` are closed, so `records(in:)` skips a line with any other value without a word. After Issue 22 the day file holds categories (`effects`, `trust`, `app`, …) that a `koko` built before it, such as a worktree or `.build` copy, skips. One unreadable day file fails the whole command (`EventLogFile.read` throws at :73, `KokoCommand` returns `cannot_read_event_log` at :205-207) | Open enums that keep the raw name. stderr: `koko: skipped <n> unreadable lines`. A warning per unreadable file | n/a |

Notes:
- **Rounding.** The `.iso8601` decoder already reads fractional seconds, so a new reader reads old files and an older `koko` reads new times. The obvious encoder, `ISO8601FormatStyle(includingFractionalSeconds: true)`, truncates: decoding `…31.482Z` gives `…31.4819999`, which formats as `.481`. The reviewer measured 496 of 1,000 millisecond values printed 1 ms early after a decode and re-encode, and 0 of 1,000 with 0.5 ms added before formatting. A `.125` fixture is binary-exact and hides this; test with a value such as `.482`.
- **Re-encoding.** Issue 22 gives the record an optional `private` field, and `koko log --json` without `--private` re-encodes each record to leave it out. So the rounding must be right at encode; echoing the raw line does not avoid it.
- **The reader.** `koko log` reads through `readEventLog: () throws -> Data?` (`Sources/KokoCLI/KokoCLI.swift:32`), which cannot carry a per-file failure. `--category` accepts only the names `Category(rawValue:)` knows (`Sources/KokoCore/Command/CommandParser.swift:480-507`).
- **Line numbers** are at 1af3eea8. Issue 22 changes `EventLogRecord`, `EventLog`, `KokoCommand` and the `koko log` docs before this Issue runs.

## Acceptance criteria

- [x] **`seq`:**
  - every record written has `seq`: 1 for the first record of a run, which is Issue 22's launch record, then one more per record, in the order the records are queued;
  - no number repeats when the main actor and the socket accept thread write at once;
  - `koko log --json` shows it; the text lines do not.
- [x] **Milliseconds:**
  - the record's time is ISO 8601 in UTC with milliseconds, for example `2026-11-27T10:15:31.482Z`, rounded half-up, so a decode and re-encode gives the same text;
  - a record from an older file (whole seconds, no `seq`) still decodes;
  - `koko log` prints the time with milliseconds.
- [x] **Unknown values:** `Category` and `Level` decode a value they do not know and keep its text. `koko log` prints such a record, and `koko log --json` prints it with the same category and level text. `--category` still accepts only names koko writes.
- [x] **Skipped lines:** `koko log` prints `koko: skipped <n> unreadable lines` to stderr when n is above 0, and nothing about it when n is 0. The exit status is unchanged.
- [x] **One unreadable file:** `koko log` prints the records of the other day files, warns on stderr naming the file, and exits 0. When no day file can be read, it still exits 1 with `cannot_read_event_log`.
- [x] **Docs:**
  - `docs/spec/cli.md` "koko log" (:13, :76-80): the millisecond time, `seq` in `--json`, the skipped-lines count and the per-file warning;
  - `docs/spec/persistence-and-recovery.md:252`: the record's `seq` and millisecond time;
  - `docs/spec/cli.md:716`: `savedAt` is "to the second as `koko log` prints it", which no longer holds; keep "to the second" and drop the comparison;
  - `Sources/KokoCore/ReadModel/KokoCommandHelp.swift`: the `koko log` exit text.
- [x] **Tests, written first and seen failing:**
  - `EventLogRecord` round-trip with `.482`, in `EventLogRecordTests`, and an older line with whole seconds and no `seq`;
  - decoding an unknown category and an unknown level keeps their text and re-encodes them unchanged;
  - `seq` over several writes, including writes from two tasks;
  - `koko log` over a folder with a torn line and an unreadable file: the good records are printed, stderr has `skipped 1 unreadable lines` and the file's name, the exit status is 0. A folder with only unreadable files exits 1.

## Comments

- 2026-12-02: Filed from the logging audit at 62443f28. Line numbers are at that commit. Not reproduced live.
- 2026-12-02: Section 8 gives this Issue no `E2E:` line, but the launch record is a new line in category `events`, which the oracle streams. The line matches none of the oracle's shapes, so no scenario should change; triage can add `E2E: quick` if it wants a live check. The `koko log` and record changes have no display dependence, and nothing was checked on several displays.
- 2026-12-02: P1-05's launch record, without the `settings` field, moved to Issue 22, the MVP cut ([ranking](../work/mvp-ranking/ranking.md)). `seq`, milliseconds, the open enums and the per-file reader stay here. Notes from the review ([validate-01-02-21](../work/mvp-ranking/validate-01-02-21.md)); the reviewer measured these and I did not re-check them:
  - the drag lines cited as evidence are `.debug` and never reached the file;
  - formatting milliseconds by truncation printed 496 of 1,000 values 1 ms early, so round half-up;
  - the `--json` encode-failure count guards a path that does not fail in practice.
- 2026-12-02: Triaged to `ready-for-agent` on the owner's choice, to run after Issues 22-26.
  - **Cut:**
    - the launch record, which is Issue 22's (category `app`, no `settings` field);
    - the `settings <ok/new/set-aside>` field: it cannot say "hotkeys replaced" or "variants ignored", and Issue 14 logs the settings outcome;
    - the `--json` encode-failure count: re-encoding a record just decoded does not fail;
    - the drag evidence.
  - **Kept, against the reviewer's smaller slice:** `seq`, the open enums and the per-file reader. The reviewer deferred the open enums until new categories exist; Issue 22 adds them.
  - **No `E2E:` line:** with the launch record gone, nothing here changes the desk or a line the oracle reads. e2e never reads the day files.
  - **Blocked by 22:** it adds the `private` field and the new categories to the same `EventLogRecord`, and the launch record that takes `seq` 1.
  - **Discovery:** `work/01/discovery.md` was written before this cut and before Issue 22. Its launch line, `LiveSettingsFile` outcome and encode-failure count are out of scope, and its `.125` fixture hides the rounding error.

- 2026-12-02, branch `issue/01-record-identity-and-an-honest-reader`: docs: update discovery for record seq, millisecond time and the log reader; feat: event log records carry seq, a millisecond time and unknown names; feat: the event log file numbers each record and reads day files one by one; feat: koko log reads each day file apart and reports what it skipped; docs: describe seq, millisecond times and the koko log warnings; docs: review record seq, millisecond time and the log reader; docs: name the test-only event log readers in their doc comments; docs: re-review the test-only reader comments. Deliver: Review round 1 (claude): APPROVED, with one minor finding. Fixed, minor: after this change, `EventLogFile.read(folder:)` (Sources/KokoPlatform/EventLogFile/EventLogFile.swift) and `EventLogRecord.records(in:)` (Sources/KokoCore/EventLog/EventLogRecord.swift) are called only by tests. I used the review's second option: both doc comments now say they are the tests' readers and name what `koko log` uses instead (`readDayFiles(folder:)` and `decoded(from:)`). I did not move the tests to the newer functions because six test files in two targets call these two, and moving them would only rewrite test plumbing. The resolution is recorded in .scratch/logging-audit-2026-12-02/work/01/review.md. Checks: the typecheck (`swift build --build-tests && scripts/lint.sh`) exited 0. EventLogRecordTests.swift and EventLogFileTests.swift each exited 0. Not checked: the change touches comments only, so no other tests were run. Tests: exit=0 at 2b875345 (log /Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github.worktrees/test-logs/logging-audit-2026-12-02/01-deliver.log). Reviews: round 1: APPROVED (.scratch/logging-audit-2026-12-02/work/01/review.md, by claude); round 2: APPROVED (.scratch/logging-audit-2026-12-02/work/01/review-2.md, by claude).

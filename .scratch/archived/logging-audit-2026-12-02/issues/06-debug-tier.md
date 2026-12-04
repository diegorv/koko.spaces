# 06: The `.info` and `.debug` lines of every category reach an always-on debug tier that `koko log --debug` merges with the events tier

**Status:** wontfix
**Blocked by:** 01, 02

**What to build:** Add a second day file, `debug-YYYY-MM-DD.jsonl`, beside `events-*.jsonl`. Every line written at `.info` or `.debug` through `EventLog`, in any category, goes to it, with its own retention (7 days, 250 MB, 50 MB per day) and a single `log capped` marker line when a day hits its cap. `koko log --debug` reads both tiers and prints them in `seq` order. The records of both tiers have the same shape, the `private` field of Issue 21 included.

Source: logging audit 2026-12-02 ([report](../report.md), section 8, Issue 06)
Decisions: D1 decided by the owner (the private part is a separate `private` field of the record, printed only with `koko log --private`; Issue 21 adds the field and the flag, Issue 20 the SW-28 amendment); D2 decided by the owner (two always-on tiers); D3 recommended, open at triage (debug tier 7 d / 250 MB / 50 MB per day, one `log capped` marker); D12 recommended, open at triage (`.info` goes to the debug tier)

## Problem and evidence

The day file keeps `.notice` and above only. `EventLog.recorded(_:)` (`Sources/KokoPlatform/EventLogFile/EventLog.swift:39-46`) maps `.info` and `.debug` to nil, and `log(...)` returns before it calls the file (`EventLog.swift:33`). So every `.debug` line that goes through an `EventLog` today exists only in the unified log, and only while `log stream` runs:
- the `processed` lines of `activated`, `parkLanded`, `pointer` and quiet `observed` events (`Sources/KokoPlatform/Engine/EventLogLine.swift:55-73`);
- the `handled` line of a successful socket read (`Sources/KokoPlatform/CommandSocket/CommandLogLine.swift:71-77`).

The report puts the share of the 14k-55k events a day that reach a file at about 2-4 %. Section 5.4 and 5.5 mark 40 rows `D` (debug tier only) or a mix with `Y`, `R` (listed below). The debug tier is where their `.debug` half goes. The about 115 P3 traces of section 5.6 are all `.debug` too and have no Issue; this Issue gives them a place to go and does not write them.

The pieces this Issue changes:
- `EventLogFile` has one set of limits: 30 days, 100 MB total, checked only when a new UTC day file is created (`EventLogFile.swift:20-22, 106, 115-132`). Issue 02 adds the in-day cap and the `log capped` line; this Issue makes those limits a per-tier setting.
- `EventLogFile.read(folder:)` reads only names that start with `events-` (`EventLogFile.swift:68-82`).
- `EventLogRecord.Level` has `notice`, `error` and `fault` only (`Sources/KokoCore/EventLog/EventLogRecord.swift:17-21`); Issue 01 makes it decode unknown values and adds `seq` and the millisecond time.
- `koko log` parses `--last`, `--category` and `--json` (`Sources/KokoCore/Command/CommandParser.swift:507`) and prints through `KokoCommand.log` (`Sources/KokoCore/ReadModel/KokoCommand.swift:196-225`).
- `EventLog` hands the file the public part only (`EventLog.swift:34`); Issue 21 adds the `private` field to the record, and the debug tier writes it the same way.

One decision this Issue has to make: `seq` restarts at each launch, so merging by `seq` alone cannot tell two runs apart, and a run with no debug record has nothing to pair with. The proposal below is that the `launch` record of Issue 01 is written to both tiers, and the reader starts a new run at each `launch` record.

Rows whose `.debug` line lands in the debug tier. Another Issue writes each line; this Issue gives it the file. Issues 13, 15 and 19 are blocked by this one. Issues 07, 08, 11, 12, 14, 17 and 18 also write some of these lines, and until this Issue lands those reach the unified log only.

| Rows | Writer | What goes to the debug tier |
|---|---|---|
| P1-12, P1-15, P1-66, P1-69, P2-20 | 07 | accepted park landings, per-step durations, each replaced pending move, focus feedback taken as koko's own, per-effect durations |
| P2-60 | 08 | desk memory per display after a switch |
| P1-136, P2-61, P2-62 | 11 | restore frame decisions, a window's display changing in a restore, a pointer move not made |
| P1-23 | 12 | per-window relaunch visibility |
| P1-125, P1-129, P1-140, P1-141, P1-156, P2-64, P2-73 | 13 | placement follow-ups, eligibility, park corner, fill skips, place capture, `lastFocused` untouched, per-window display-change frame mapping |
| P2-09, P2-10 | 14 | `state.json` and snapshot writes |
| P1-77, P1-80, P1-81, P1-88, P1-89, P2-06, P2-07, P2-08, P2-25, P2-27 | 15 | AX and scan traces: unread focused window, cancelled calls, plan steps, ignored foreground notices, cancelled scans, scan triggers and timing, watch registration |
| P2-53 | 17 | build panel name commit ignored |
| P1-98, P2-35, P2-36, P2-91 | 18 | pointer grab moves, hotkey registration, queued mouse events, grab choice |
| P1-105, P2-02, P2-38, P2-40, P2-41, P2-42 | 19 | focus border hidden, revision bumps, replaced HUD message, overlay and menu traces |

Volume: the report estimates 5-12 MB a day for the debug tier. That is an estimate, not a measurement. The 50 MB per-day cap and the 250 MB total are the bound if it is wrong.

## Acceptance criteria

- [ ] A record written through `EventLog` at `.info` or `.debug`, in any category, is appended to `debug-YYYY-MM-DD.jsonl` (UTC day, mode 0600, same folder as `events-*`). A record at `.default`, `.error` or `.fault` goes to `events-*` only. The unified-log write is unchanged.
- [ ] `EventLogRecord.Level` gains `info` and `debug`. A debug-tier record carries the same fields as an events-tier one: `seq`, the millisecond time, `category`, `level`, `text`, and `private` when the call had a private part (omitted otherwise). If Issue 21 has landed, the debug tier writes `private` through the same code; if not, Issue 21 adds it to the debug tier.
- [ ] One `seq` counter per run serves both tiers: it is assigned before the tier is chosen, so the merged order is the order the lines were written.
- [ ] The `launch` record of Issue 01 is written to both tiers.
- [ ] Debug-tier retention: when a debug day file is created, files older than 7 days are removed, then the oldest while the debug files hold more than 250 MB. A debug day file that reaches 50 MB gets one `log capped` line (the line Issue 02 defines) and no further record that day.
- [ ] The events tier keeps its limits from Issue 02, 30 days and 100 MB with its in-day cap. Pruning one tier never removes a file of the other.
- [ ] `finish()` drains both tiers.
- [ ] `koko log --debug` reads both tiers and prints the records in `seq` order, run by run, a run starting at each `launch` record. `--last <n>`, `--category`, `--json` and `--private` apply after the merge. Without `--debug`, `koko log` reads the events tier only, as today. `--debug` with events files and no debug files prints the events tier without an error. Skipped-line counts and unreadable-file warnings come from Issue 01's reader and cover both tiers.
- [ ] Tests, written first and seen failing:
  - tier routing: a recording sink with a record at each of `.debug`, `.info`, `.default`, `.error` and `.fault` puts each in the right file;
  - retention: 7 days, 250 MB, and 50 MB per day with the `log capped` line written once; the events tier is untouched by a debug prune and the other way round;
  - merge order: two runs, `seq` interleaved across the tiers, one run with no debug record, and `--last` over the merged list;
  - `CommandParser` for `--debug`, alone and with `--last`, `--category` and `--json`;
  - `koko log --debug` output, text and `--json`.

## Comments

- 2026-12-02: Filed from the logging audit at 62443f28. Line numbers are at that commit. Not reproduced live.
- 2026-12-02: The `private` field and `koko log --private` are Issue 21, which waits on 01 only. Whichever of 06 and 21 lands second makes the debug tier carry the field.
- 2026-12-02: The two-tier docs (`persistence-and-recovery.md` Event log, `cli.md` for `koko log`, SW-28) are Issue 20.
- 2026-12-02: Issue 02 was cut at triage to its quit flush. Its in-day cap (P1-03) left it, and the reviewer proposes building it here as an `EventLogFile` parameter both tiers share ([validate-01-02-21](../work/mvp-ranking/validate-01-02-21.md)). Its row and criteria are in Issue 02 at a21ede88.
- 2026-12-03: Closed as `wontfix` on the owner's choice, after the review of the remaining Issues against the code at b5214e59 ([review](../work/review-2026-12-03/review.md)). This withdraws D2 (two always-on tiers). Three producers write below notice today: the `processed` line of an event that changed nothing (an observation or a mouse press, with its kind, queue depth and effect count only), a successful read over the socket, and the `pointer moved to` point. The `#<n>` index on the kept lines already counts the quiet events between them. The tier needs an in-day cap, a writer that keeps its file open and a reader that merges two files, about 500 lines, and answers no question of the 15 replayed bugs. It would not have answered B1's gap either: a cancelled scan never reaches the Engine (`bug-audit-2026-12-02` Issue 01). The rows other Issues sent to the tier are dropped or written at notice on change. If a gap ever needs the kinds of the quiet events, a per-kind count on the next kept line needs no second file.

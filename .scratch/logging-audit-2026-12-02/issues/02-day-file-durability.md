# 02: A quit waits for the day-file writer, a failed write leaves a gap line, and one day cannot outgrow its cap

**Status:** needs-triage
**Blocked by:** none

**What to build:** Quit waits, for at most 1 s, until the day-file writer has written the records it holds, before koko answers AppKit. When a write fails, the next good write is preceded by a line that says how many records were lost. A day file that reaches its size cap gets one `log capped` line and takes no more records until the next UTC day.

Source: logging audit 2026-12-02 ([report](../report.md), section 8, Issue 02)
Decisions: D3 (events tier 30 days / 100 MB plus an in-day cap): recommended, open at triage. The value of the in-day cap is not set by the report.

## Problem and evidence

| ID | Where | Silent today | Proposed line | Reaches the file | Volume |
|---|---|---|---|---|---|
| P1-01 | `Sources/KokoPlatform/EventLogFile/EventLogFile.swift:63-66`; `Sources/KokoSpaces/KokoSpacesApp.swift:33`; `Sources/KokoSpaces/AppDelegate.swift:18-24`; `Sources/KokoPlatform/Engine/Engine+Termination.swift:16-26, 37-43` | `finish()` has no caller outside tests, and the file is a local in `KokoSpacesApp.init`, so nothing awaits the writer at quit. Records still queued when the process ends are lost | `quit flushed <k> records in <ms> ms` | no: it follows the flush, so only the unified log can hold it | 1 per run |
| P1-02 | `EventLogFile.swift:92-110` (the catch at :107-109) | A failed append goes to the bare `event-log` Logger and the record is lost. There is no count and no gap in the file. The public error text holds the home path | `log gap: <k> records not written (<code>) since <time>`, written before the next record that does reach the file, `.error` | yes, written by `EventLogFile` itself | rare |
| P1-03 | `EventLogFile.swift:102, 106, 112-132` | Prune runs only when a new UTC day file is created, and there is no cap inside a day, so a noisy day is unbounded until midnight UTC. At that moment the size loop (:127-131) removes the oldest files first, and the noisy day with them when it alone is over the total cap. The incident day's log is gone the next day | `log capped: day file at <MB>, dropping until next day`, once, `.error` | yes, written by `EventLogFile` itself | rare |

How the quit path runs today:
- `AppDelegate.applicationShouldTerminate` calls `Engine.terminate(reply:)`. The reply happens in `replyToTermination` (`Engine+Termination.swift:37-43`) from two places: after `quit()` finishes (:22-25), or at `Engine.terminationTimeout` of 3 s when an app hangs (:18-21).
- Today the cost is small: 94 of 94 relaunches in the day files follow a `quit` line, because the Engine yields it before the restores and the state write. The timeout line (:19) is logged right before the reply, so it would almost always be lost once the flush is missing.
- A flush on both reply paths makes the worst case about 4 s (3 s timeout plus 1 s flush). The spec's quit wait of about 3 s (`Engine.terminationTimeout`) needs a word on the flush when this lands.

`EventLogFile` gives no way to make its write fail in a test: `append` calls `open` and `write` directly. The in-day cap needs a size per day, either counted by the writer or read from the file.

Not in this Issue: the public error text at `EventLogFile.swift:108` is a privacy fix in Issue 04, and a second tier with its own cap (debug, 50 MB a day) is Issue 06. The cap here must be a parameter, so Issue 06 can reuse it.

## Acceptance criteria

- [ ] Quit awaits `EventLogFile.finish()` for at most 1 s before it replies to AppKit, on the normal path and on the 3 s timeout path. The file reaches the termination code through the composition root, in a form an Engine test can drive (for example a flush closure the Engine awaits before it calls `reply`).
- [ ] The line after the flush, `quit flushed <k> records in <ms> ms`, goes to the unified log. It is not written to the file, which is closed by then.
- [ ] After a failed append, the next record that is written is preceded by `log gap: <k> records not written (<code>) since <time>` at `.error`. `<k>` counts every record lost since the last good write, `<code>` is the error's code, and `<time>` is the time of the first lost record, in ISO 8601 UTC. Nothing is written while writes keep failing.
- [ ] A day file that reaches the in-day cap gets one `log capped: day file at <MB>, dropping until next day` line at `.error`, takes no later record that day, and writes nothing more about it. The cap is an `EventLogFile` parameter. Its value is chosen at triage (D3) and must be below the total cap.
- [ ] At the next UTC day's first record, a day that stopped at the cap is not removed by the size loop while older days can be removed instead.
- [ ] Tests, written first and seen failing:
  - [ ] `EventLogFile` with an injected failing writer: the gap line has the right count, code and first time, appears once, and the record after it is also in the file;
  - [ ] the cap, with a small cap: one `log capped` line, later records dropped, the next day's file is written and the capped day survives its prune;
  - [ ] a termination test: the last line logged before the reply is in the file when the reply runs, and a flush that never returns still lets the reply happen after 1 s.

## Comments

- 2026-12-02: Filed from the logging audit at 62443f28. Line numbers are at that commit. Not reproduced live.
- 2026-12-02: Not included: the 31 retained files (the cutoff keeps today plus 30 earlier days), a P3 nit in the report. Nothing here depends on a display, and nothing was checked on several.

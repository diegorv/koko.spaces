# Log pipeline review: how a line reaches disk, and what "maximum logs" would take

Scope: the log pipeline itself (EventLog, EventLogFile, EventLogRecord, `koko log`, the wiring, the quit path), not per-file gaps. Read in full: the files the task lists, their tests, SW-7/28/32/35/45, the spec's "Event log" and "koko log", and the e2e events oracle.

What I measured on this Mac, read-only, on 2026-12-02 at about 17:00 local (-0300). Swift 6.4.2, macOS 26.7.3:

- koko's day files: `ls -l` and line counts of `~/Library/Application Support/dev.diegorv.koko-spaces/events-*.jsonl`. There are 5 files, 2026-11-28 to 2026-12-02, with 4,850 records, about 202 B each and 27-330 KB per day.
- The unified store: `/usr/bin/log show --last 72h --style compact --predicate 'subsystem == "dev.diegorv.koko-spaces"'`, which ran without sudo and gave 243,476 lines.
- A Swift script in the session scratchpad that checks whether `JSONDecoder.dateDecodingStrategy = .iso8601` accepts fractional seconds. It does. `.iso8601` encoding drops them.

Anything below marked "from memory" was not checked here.

---

## Summary

- Only the `events` and `socket` lines at notice level or above reach koko's file. That is about 2-4 % of what the Engine handles. Measured: the Engine handled about 14k-55k events per day (from the `#n` indexes), and the files kept 159-1,692 records per day. The files hold **zero** `error` or `fault` records. Every real error goes to a bare `Logger` and so only to the unified log, for example the 44 `effects` "effect not carried out" errors in the last 10 hours.
- The unified store kept koko's notice lines for only **about 10 hours** at the time of the check. The oldest KokoSpaces notice line was 07:08 local. The file still holds 190 app records from 23:25-07:08 that the store has already dropped. The test runner makes this worse. `swiftpm-testing-helper` wrote **241,127 of the 243,476** subsystem lines in 72 hours, under koko's own subsystem and categories. 69,470 of them have the exact shape of an Engine `processed` line.
- `EventLogFile.finish()` exists but is **never called** on the quit path. Today this costs almost nothing: all 94 sessions in the files that were followed by a relaunch show their `quit` line. The cost grows once more lines are routed to the file. The timeout line is logged right before the reply that ends the process.
- The size cap is checked only when a new UTC day's file is created. Nothing bounds a single day. When the next day starts, the prune deletes that whole noisy day and every older one.
- A record lacks four things: time below the second (63 % of records share their second with another), a launch marker (pid, version, build), the private part, and the effects.
- Recommendation, one path in three phases (section D.10): route every category through `EventLog`, keep every level always on in a second, shorter-lived tier of files, add the record fields, flush on quit, and add `koko log` filters. Keeping the private part is left to the owner. Cost: about 45 call sites in 19 files rewritten to the two-part API, roughly 5-12 MB per day of disk, and amendments to the spec, SW-28 and the tests. The e2e oracle is unaffected as long as existing `events` texts stay byte-identical.

---

## A. From call site to disk, and every way a line is lost

### A.1 The path a line takes

1. **Call site.** A component calls `EventLog.log(level:_:private:separator:)` with a public string and an optional private string (`Sources/KokoPlatform/EventLogFile/EventLog.swift:22-25`). There are 9 call sites in all of Sources:
   - `AppDelegate.swift:42` (URL)
   - `HotkeyService.swift:139` (hotkey)
   - `Engine.swift:432` (processed)
   - `EffectDispatcher.swift:131, :135, :228, :232` (dropped park, movePointer)
   - `LiveHUD.swift:52` (announce)
   - `LiveCommandSocketServer.swift:240, :298, :302` (socket)
2. **Unified log first.** It goes out synchronously through `Logger.log(level:)`, with the public part `.public` and the private part `.private` (`EventLog.swift:26-32`).
3. **Level filter.** `recorded(_:)` maps `.fault` to fault, `.error` to error, `.info`/`.debug` to nil (dropped), and anything else to notice (`EventLog.swift:39-46`). With no file, as in tests and every default argument, the line stops here (`EventLog.swift:33`).
4. **Record.** `EventLogRecord(time: Date(), category:, level:, text: publicPart)`. The private part is discarded at this point (`EventLog.swift:34`, `EventLogRecord.swift:26-27`). Only two categories can exist, `events` and `socket` (`EventLogRecord.swift:10-13`).
5. **Queue.** `continuation.yield(record)` goes into an unbounded `AsyncStream` (`EventLogFile.swift:34, 58-60`) and returns at once. Producers are the main actor and the socket's accept thread (`LiveCommandSocketServer.swift:240` runs on that thread). Yield order is file order.
6. **Writer.** One unstructured task drains the stream (`EventLogFile.swift:36-40`). KokoPlatform has no default isolation (`Package.swift:25-29`), so it runs off the main actor. Each record goes through `append`, which is `@concurrent` (`EventLogFile.swift:94-110`):
   - JSON-encode with a new `JSONEncoder`. Keys are sorted and the time is `.iso8601`, to the second (`EventLogRecord.swift:38-43`).
   - `createDirectory`, then `fileExists` to decide `isNewDay`.
   - `open(O_WRONLY|O_APPEND|O_CREAT|O_CLOEXEC, 0600)`, write through a `FileHandle` that closes on dealloc, then close. That is one open and one close per record (`EventLogFile.swift:97-105`).
7. **Prune**, only if this append created the day's file (`EventLogFile.swift:106, 115-132`):
   - Remove names lexically below `events-<today-30d>.jsonl`.
   - Then remove the oldest files while the total is above 100,000,000 B.
8. **File naming.** One file per UTC day of the record's own `time` (`EventLogFile.swift:85-90`). Both categories share one file, wired once in the composition root (`KokoSpacesApp.swift:32-34, 66, 105`).
9. **Read.** `koko log` concatenates every day file sorted by name (`EventLogFile.swift:70-82`), decodes every line and skips any that fails (`EventLogRecord.swift:47-51`). It then filters by category, takes `suffix(last)` and prints the time to the second in UTC (`KokoCommand.swift:196-223`).

### A.2 Every way a line is lost or never written

| # | Loss path | Where | Impact today | Evidence |
|---|---|---|---|---|
| L1 | Every category other than `events`/`socket` uses a bare `Logger`, so the file never sees it. This covers 19 categories and about 45 calls: 24 `.error`, 18 `.notice`, 1 `.debug`, 2 `.log`. | `EventLogRecord.swift:10-13`. Bare loggers, for example `EffectDispatcher.swift:26`, `Engine+Termination.swift:9`, `KokoSpacesApp.swift:13`, `LiveCommandSocketServer.swift:21`, `EventLogFile.swift:24`. | **High.** All 4,853 records in the files are `notice`. The store shows 44 `effects` errors in 10 h, 41 `trust` grants and 24 `termination` lines, none of them in the file. | grep of Sources, `log show` breakdown |
| L2 | `.info`/`.debug` are dropped before the file. This covers the launch, activations, pointer events, observations and landed parks that changed nothing, and successful CLI reads. | `EventLog.swift:43`; `EventLogLine.swift:55-73`; `CommandLogLine.swift:74-77` | **High.** About 2-4 % of handled events are kept: 14k-55k handled per day against 159-1,692 records. One session reached `#23556`. | `#n` indexes in the files |
| L3 | The private part is discarded: HUD text, CLI selectors and names, bundle ids, messages, error messages and choices. | `EventLog.swift:34`; spec `persistence-and-recovery.md:248` | Medium. After the fact you cannot tell which app or window name was involved, and window keys cannot be mapped back because `state.json` only holds the present. | |
| L4 | Records still queued at quit are lost because `finish()` is never awaited. The quit path is `AppDelegate.applicationShouldTerminate` → `Engine.terminate` → `Engine.quit` → `replyToTermination` → `sender.reply(...)` → AppKit exit. `EventLogFile` is a local in `KokoSpacesApp.init`, so AppDelegate cannot reach it. | `AppDelegate.swift:18-24`; `Engine+Termination.swift:16-26`; `Engine.swift:327-337`; `KokoSpacesApp.swift:33`; `EventLogFile.swift:16-17, 63-66`. `finish()` has no caller outside tests. | **Low today.** The Engine's `quit` line is yielded before the restores and the state write (`Engine.swift:432` versus `:478-484`), so the writer has hundreds of ms to catch up. All 94 relaunches in the files follow a `quit` line. It grows once more lines are routed: `Engine+Termination.swift:19` ("quit restores unfinished at the timeout") is logged immediately before the reply and would almost always be lost. | `all.txt` analysis |
| L5 | Crash: the in-flight records are lost. The unbounded stream is in memory only. A trap takes them, and that is precisely the last few ms before the crash. | `EventLogFile.swift:34-40` | Medium. A real crash path exists: the AppKit constraint loop described at `LiveHUD.swift:39-44`. From memory, not verified: `os_log` lines are already in logd's buffers, so the unified log keeps them through a crash. That holds only within its roughly 10-hour window. | |
| L6 | A reducer trap leaves no line for its event. The `processed` line is built after `state.handle` returns, so neither sink names the event that crashed. | `Engine.swift:417-433` | Low. There is no `precondition`/`fatalError`/`try!` in Sources, so only runtime traps (index, unwrap, overflow) could do this. | grep |
| L7 | A write failure is logged per record at `.error` in `event-log` (unified only, which cannot be the file anyway). Nothing counts the drops and no marker is written when writes resume, so the file shows a silent gap. The public error text includes the full path, with the home folder's user name. | `EventLogFile.swift:92-109` | Low (no failure seen), but invisible when it happens. | |
| L8 | The prune removes whole days, oldest first, past 100 MB, but only when a new UTC day's file is created. A noisy day is unbounded until midnight UTC. At the next rollover the prune deletes that day and every older day, so the incident day's log is gone the moment the next day starts. | `EventLogFile.swift:102, 106, 123-131` | Low today, where all files total about 1 MB. Real once debug lines are written. | |
| L9 | UTC days: a record goes to the file of its own UTC day, and `koko log` prints UTC. The local day boundary is 21:00 here. | `EventLogFile.swift:85-90`; `KokoCommand.swift:218` | Cosmetic. There is no loss: a late record of yesterday is appended to yesterday's file, which sorts first. | |
| L10 | Ordering: file order is yield order (single consumer, SW-7). Within a second only the file order says which came first, and the time cannot tie a file line to a `log show` line that has microseconds. | `EventLogRecord.swift:37-41` | Medium. 3,062 of 4,850 records (63 %) share their second, with up to 9 in one second. No out-of-order times were seen. | |
| L11 | Decode compatibility: `Category` and `Level` are closed enums. A record with a new category or level fails to decode, and `records(in:)` skips it silently. An older `koko` binary, for example one from another worktree, would hide every record of a category added later, with no warning. | `EventLogRecord.swift:10-21, 47-51` | None today. A trap for D1 and D2. | |
| L12 | The unified log is mixed. The test runner and other koko builds log under the same subsystem and categories, and the documented predicates do not filter by process. Test-runner lines push into the same store. From memory, not verified: whether that shortens koko's own retention. | `Engine.swift:208` (the default `EventLog(.events)` used by Engine tests), `LiveCommandSocketServer.swift:50`, `LiveHUD.swift:26`. Predicates: `persistence-and-recovery.md:238`, `swift.md:81`, `e2e/src/oracles/events.ts:119`. | **Medium for debugging, plausible for e2e.** 241,127 of 243,476 lines in 72 h came from `swiftpm-testing-helper`, 216,987 of them in `events`, and 69,470 of those match the oracle's `processed` regex. Separately, 20+ KokoSpaces sessions today with another settings folder (padding 30.0) wrote to the store but not to this file. | `log show` breakdown |

### A.3 Bugs and weak spots in EventLogFile and around it

1. **No flush on quit** (L4). This is a known limit, stated at `EventLogFile.swift:16-17` and in the spec at `:248`. It is cheap to fix: hand the file to AppDelegate the way `AppDelegate.engine` is handed over (`KokoSpacesApp.swift:73`), then await a bounded `finish()` before `sender.reply`.
2. **No cap within a day, and the prune deletes the incident day** (L8). `isNewDay` is the only trigger (`:102, :106`). With debug lines, a runaway observation loop at 100 lines/s is about 0.9 GB/day at ~110 B per line.
3. **The newest day is not actually protected.** The spec says "the newest day is never removed by the size cap" (`persistence-and-recovery.md:248`), but the loop at `EventLogFile.swift:127-131` would remove the newest file too if it alone were over the cap. It holds today only because the newest file has a single record when the prune runs. This is a nit, but it becomes real if the cap is ever checked during the day.
4. **Retention keeps 31 files.** The cutoff is the name of today-30 d and only names lower than it are removed (`:118-122`), so today plus 30 earlier days stay. The test checks 31 versus 29 days, never the boundary (`EventLogFileTests.swift:71-87`). Nit.
5. **Cost per record.** There is a new `JSONEncoder` (`EventLogRecord.swift:39`), then `createDirectory`, `fileExists`, `open`, `write` and `close` (`EventLogFile.swift:99-105`). That is fine at fewer than 2k records per day. At 50k+ per day, keep the day's fd open and reuse one encoder. There is no fd leak: the FileHandle closes on dealloc on both paths, and a failed `open` throws before any fd exists.
6. **No silent gap marker.** On a write failure there is no count and no "dropped N records" record (L7).
7. **`koko log` reads everything.** `EventLogFile.read` loads every day file into one `Data` (`:70-75`), and `records(in:)` decodes every line before `suffix(last)` (`KokoCommand.swift:212-214`). This is trivial at today's 1 MB. At the 100 MB cap it means about 500k records decoded for `--last 20`. One unreadable file also fails the whole command (`:73`).
8. **Closed enums hide new records from older readers** (L11).
9. **Privacy marks that a blanket route would leak into the file.** Both lines below go to the unified log today:
   - `Engine+Termination.swift:33-34` logs the arrangement combination and profile name `.public`. The store shows "quit saved the arrangement of Alienware,built-in in profile home". This contradicts `EventLogLine.swift:149` ("The combination holds the owner's slot names, so it stays out").
   - `EffectDispatcher.swift:287-289` logs `failureSummary`, which includes the bundle id (`:333-342`), as `.public`. The CLI log treats bundle ids as private (`CommandLogLine.swift:9-11`).
10. **Test-runner and multi-build pollution of the unified log** (L12). Engine, HUD and socket tests use the default `EventLog(...)`, which writes to the real subsystem. The e2e oracle filters on subsystem and category only (`events.ts:119`), so a `swift test` run during an e2e run could feed it `#3 switchToNumber 2 queued 1 effects 3`-shaped lines (for example from `EventLogTests.swift:51-55`). A "nothing changed" checkpoint waits on `handledBy` (`e2e/src/dsl/runner.ts:256`) and could be satisfied by a test's line. This is plausible and not reproduced.
11. **Small items:**
    - `KokoCommandTests.swift:782` still names a single `events.jsonl` (cosmetic).
    - The `socket` lifecycle lines share the category name `socket` with the request lines but bypass the file (`LiveCommandSocketServer.swift:21, 105, 126`). `log show --predicate category == "socket"` and `koko log --category socket` therefore disagree.

### A.4 What the files show

- 5 day files, 27-330 KB per day, about 1.0 MB in total. At this rate the 30-day retention is the binding limit, and the 100 MB cap is about 300 days away.
- Kinds on 2026-12-01: 415 `activated` lines kept only because `shown` changed, 344 `switchToNumber`, 319 `url`, 265 `announce`, 32 `quit`, 31 `launched`, and so on. There were 23 `socket` records, 3 kept `observed` and 4 dropped parks.
- The file already answers an open point. Several sessions start with `url switchToNumber 1` and then `#0 switchToNumber 1 queued 1 shown [] -> [] effects 0`. That means a launch URL is queued before `launched` and changes nothing, which is what `docs/spec/bar-bridge.md:223` asks someone to check on the real Mac.

---

## B. What a record lacks for debugging

| Field | Why it matters | Cost | Verdict |
|---|---|---|---|
| Sub-second time | 63 % of records share a second. Without it, file lines cannot be lined up with `log show` (microseconds), with crash reports, or with e2e timestamps. | Encoding needs a custom strategy, such as `Date.ISO8601FormatStyle(includingFractionalSeconds: true)`. Decoding already accepts fractions (verified here). Changes: `EventLogRecordTests`, `KokoCommandTests`, `cli.md:80` ("to the second"). | **Worth it.** It costs about 4 B per record. |
| Sequence number (per launch, assigned at yield) | Makes write failures (L7), lost tails (L4, L5) and reordering visible as gaps. The Engine's `#n` covers only `processed` lines and resets every launch. | A counter in `EventLog` or `EventLogFile.write`, plus 1 JSON field. | **Worth it,** cheap. |
| Launch marker: pid, app version and build, macOS version, boot session | Today a session boundary is visible only when `#0` restarts. The `launched` processed line is `.debug` unless `shown` changed, and the first line of a session is often `#0 setAccordionPadding`. Nothing says which build ran, which matters on a nightly channel with many installs a day. | One record per launch from the composition root, using `AppVersion` (`KokoSpacesApp.swift:88`), `ProcessInfo` and `BootSessionReader` (`:58`). | **Worth it,** about 1 line per launch. |
| pid on every record | Groups records by session even when the launch record is lost, and separates builds that share a folder (`swift run` falls back to the same bundle id, `KokoSpacesMain.swift:12`). | About 12 B per record (6 %). | Optional. The launch record plus `seq` covers most of it. |
| The private part | The app or window name is the key fact for "which window escaped" or "which app refused". Window keys cannot be mapped after the fact. | Privacy (D3). A separate JSON field, so the public text stays as it is. | Owner decision (D3). |
| The effects | `effects 4` says how many, not which or what became of them. A lost switch hides between "the core returned a park" and "the dispatcher carried it out, replaced it, dropped it or failed". | One extra line per event with effects (D4). | **Worth it.** |
| Level beyond notice | Every level other than notice is unused in the files today, because only bare loggers emit `.error`. | Comes with D1. | Comes free with routing. |
| Category beyond events/socket | | D1, plus an open category set (L11). | Comes with D1. |

Not worth it: thread id (the main actor or the socket thread is implied by the category), and app version on every record (the launch record covers it).

---

## C. How debugging works today, end to end

1. **Live: `log stream --level debug --predicate 'subsystem == "dev.diegorv.koko-spaces" AND category == "events"'`.** This is the only place `.debug` lines (observations, activations, pointer) are visible, and only while the stream is running (`persistence-and-recovery.md:238`). Limits:
   - Private parts show as `<private>` unless private data is enabled on the Mac. From memory: that needs a configuration profile on current macOS.
   - Without `AND process == "KokoSpaces"`, test-runner lines and other builds' lines mix in (L12).
2. **After the fact: `log show --last 2h --predicate ...`.** This works without sudo (verified). It keeps notice, error and fault lines of every category, effects failures included. Limits:
   - It kept koko's notice lines for **about 10 hours** at the time of the check. The oldest KokoSpaces line was 07:08 local, while 190 app records from 23:25-07:08 survive only in the file.
   - Faults survive longer: the oldest was 2026-11-29.
   - 99 % of the subsystem's lines come from the test runner.
   - `docs/manual-checks.md:37, :63, :415` rely on it for "effect not carried out" counts, so those checks must be run within hours.
3. **`koko log [--last n] [--category events|socket] [--json]`.** It needs no sudo and works with koko stopped (`KokoCLI.swift:20, 32`; `CommandParser.swift:480-507`). Limits:
   - Only `events`/`socket` notice lines, public parts, to the second.
   - No `--since`, `--level`, `--grep` or `--follow` (`KokoCommandHelp.swift:119-135`).
   - Reads every file into memory.
   - No session boundaries.
4. **Debug menu probes** (`DebugMenu.swift:24-28`, `DebugProbes.swift:4-8`). The hotkey, mouse and move probes report **on the HUD**. Their result text goes to the HUD line's private part, so the file keeps only `announce on <screen>`, and `log show` shows `<private>`. A probe's result exists only on screen.
5. **Other sources:**
   - The Debug menu's tracked-window list, which is live only.
   - `koko state`, the current desk only.
   - `state.json` and `settings.json`, the current values only.
   - From memory: macOS crash reports in `~/Library/Logs/DiagnosticReports`, which have the stack but no koko state.

Overall limit: after about 10 hours, the file is the only record. It holds roughly 3 % of the Engine's events, no errors, no lifecycle lines and no effects. A bug found the next morning can therefore be located only to "the switch happened, N effects", never to why.

---

## D. Design for "maximum logs": options and trade-offs

### D1. Route every Logger category through EventLog to the file

- **How.** Replace the bare `Logger` calls (about 45 sites in 19 files) with the two-part `EventLog` API. `OSLogMessage` interpolations cannot be turned back into a `String`, so each call site must be rewritten into a public string and a private string.
- **What that forces.** Each rewrite is a privacy decision. Fix A.3 #9 first, because otherwise the slot names, the profile name and the bundle ids already marked `.public` land in a plain file.
- **Categories.** `EventLogRecord.Category` becomes an open set: a `String` wrapper, or an enum with an `unknown(String)` decode. `koko log --category` must then accept any name.
- **Wiring choice A: inject `EventLog` into every component.** This means many init changes. It is consistent with how Engine, HUD and socket already work.
- **Wiring choice B: a process-wide sink set once in the composition root.** For example, a `Mutex<EventLogFile?>` (SW-9) that tests leave nil. It is less churn, and the static-logger style stays. The cost is one global.
- **Gain.** Errors, trust changes, launch and termination, settings and runtime-state write failures, and mouse-tap and hotkey registration failures all reach `koko log`.
- **Cost.** Medium: mostly mechanical, but each site needs a privacy review.
- **Volume.** Small: these categories are low-rate. In the store, KokoSpaces wrote about 2,349 notice/error lines in 10 hours, all categories included.

### D2. A verbose switch that also writes .info/.debug to the file

- **Where the switch could live:**
  - A `settings.json` field: visible and persisted, and needs a Settings row.
  - A `defaults` key read every launch: this conflicts with ADR-0009's "defaults keys are read only on the first launch without settings.json", so it needs a new rule.
  - An environment variable: useless for a login-item launch.
  - A CLI toggle: needs a new socket request and a protocol change, which is heavy.
- **The core problem.** A switch must be on *before* the bug happens. "Debug after the fact" argues for **always on**, kept in its own tier (D7).
- **Volume.** Measured at 14k-55k events per day. At about 110-200 B per line that is about 5-11 MB/day for `processed` lines alone, plus D4. That is affordable.
- **Hot path.** The `processed` string is already built for every event before the level is chosen (`Engine.swift:427-433`). Writing it adds one `Date()`, one `yield`, and background encoding and I/O. Per-AX-call or per-mouse-move tracing would be 10-100x more. Keep that out by default; it is the only place a switch earns its keep.

### D3. The private part in the 0600 file, versus SW-28 today

- **Today.** The file keeps the public part only (spec `:248`). SW-28 (`swift.md:80-81`) is about the unified log's privacy marks. The file rule is a koko decision, not an OS constraint.
- **The data is already on disk.** `state.json` is mode 0644 and holds window titles (7 `title` keys) and names, and `settings.json` holds names. The new exposure is a **30-day history** of titles, names and HUD texts. It is backed up by Time Machine, readable by any process running as the user (the same as `state.json`), and printed into agent sessions whenever `koko log` output is pasted.
- **Option.** Add a separate `private` JSON field, written only when non-nil. `koko log` hides it unless `--private` is given. The public text keeps its format, so the oracle and the tests are untouched.
- **Cost.** SW-28 gains a sentence, the spec paragraph changes, plus one field and one flag.
- **Alternative.** Reclassify only bundle ids as public in the file. Bundle ids reveal installed apps, not content. This takes more per-site work and gives less.

### D4. Logging the effects list for each event

- **Do not append to the processed line.** The oracle's regex anchors on `effects (\d+)$` (`e2e/src/oracles/events.ts:38`), so any text after the count would turn every `processed` line into `other`. Changing that line format would break the oracle and `EventLogLineTests`.
- **Use a separate line after the processed one, at the same level.** For example: `effects of #12: park 41, park 42, restore 7, focus 7, announce`.
  - It contains only kinds and window keys. Positions, frames (movePointer's point) and HUD text stay out, the same rule as `EventLogLine.swift:97-102`.
  - It does not match any oracle pattern (`processed` needs ` queued N`; `hotkey`, `url`, `announce on` and `dropped park` are prefixes it avoids), so it parses as `other`.
- **Higher value: dispatcher outcomes.** Log whether each effect was carried out, replaced by a newer move, dropped (already logged), or failed with an error code (logged at `.error` in `effects`, unified only).
- **Cost.** Small: a pure function in `EventLogLine` plus tests. About one more line per event with effects.

### D5. Flushing on quit

- Pass the composition root's `EventLogFile` to `AppDelegate`, or into `Engine.terminate(reply:)` as a `flush` closure.
- In the reply, await `finish()` bounded by a short timeout (for example 0.5 s, inside or after the 3 s termination timeout), then call `sender.reply(...)`.
- Log one final "quit finished" line first.
- Records yielded after `finish()` are dropped, which is acceptable at that point.
- **Cost.** About 10 lines and a test: the reply comes after the queued records are on disk.
- **Value.** Small today (L4), necessary once D1 routes the `termination` lines.
- **Crashes are not covered.** The options are writing each record synchronously on the caller, which is against SW-45 for a main-actor caller, or only for `.error`/`.fault`. Otherwise, accept that the last few ms of a crash are lost from the file and read them from the unified log (crash-safe, from memory) and the crash report.

### D6. `koko log` filters

- **`--since <duration|time>`.** Lets the reader skip whole day files by name, so it is also the speed fix for A.3 #7. It needs a clock injected into the pure `KokoCommand.run`.
- **`--level <notice|error|...>`**, and **`--category <any>`** once D1 lands.
- **`--grep <text>`**, a substring of the text. This removes the need to pipe `--json` through `jq` or `rg`.
- **`--follow`.** Poll today's file from the last offset every 250-500 ms, handle the UTC rollover, and exit on SIGINT. It lives in `KokoCLI` (I/O). It gives a `log stream` replacement that also shows debug lines once D2 lands.
- **`--session` or `--launch <n|pid>`**, once the launch record exists. **`--local`** to print local time.
- Read newest first and stop once `--last` is satisfied.
- **Cost.** Small to medium. Pure filters in `KokoCommand` with tests in `KokoCommandTests`. Follow and the clock live in `KokoCLI`. Help and `cli.md:80` need updating.

### D7. Retention and size for higher volume

- **One tier, bigger cap** (for example 300 MB). This is simplest. But the prune removes whole days, oldest first, so one noisy day erases 30 days of notice and error history.
- **Two tiers (recommended):**
  - `events-*.jsonl`: notice, error and fault for every category, 30 days and 100 MB as today.
  - `debug-*.jsonl`: info and debug, 7 days and about 250 MB.
  - Add a **cap within each day** per tier, enforced in the writer with a running byte count. For example, debug stops at 50 MB/day and writes one "debug lines capped for today" record. This also fixes L8 for the notice tier.
  - `koko log` merges both tiers by time.
- **Compression** of old days: Foundation has no gzip. The Compression framework (from memory) would need a custom format that `koko log` also has to read. Not worth it at about 10 MB/day.

### D8. Hot-path cost (pointer, observation, AX)

- **Main-actor cost per line:** string building, which is already done for `processed`, plus `Date()` and an `AsyncStream.yield`. That is microseconds.
- **Off the main actor:** encoding and I/O. Reuse one encoder and keep the day's fd open (A.3 #5) before turning on the debug tier.
- **Never log per AX call or per mouse move by default.** A scan reads every window, and the tap sees every move. Those would need sampling or a switch.
- The unbounded stream (`EventLogFile.swift:34`) could grow if the disk stalls. With the in-day cap and these rates this is acceptable. A `.bufferingNewest(n)` policy plus a dropped-count record would bound it.

### D9. Hygiene of the unified log (independent of the file)

- Give tests their own subsystem, for example `dev.diegorv.koko-spaces.tests`, through an injectable subsystem on `EventLog` and the static loggers. Or route the test defaults to `.debug`. This stops 99 % of the subsystem's store lines.
- Add `AND process == "KokoSpaces"` to:
  - the spec's predicates (`persistence-and-recovery.md:238`) and `swift.md:81`,
  - the `docs/manual-checks.md` predicates,
  - the e2e oracle (`events.ts:119`, plus `run.test.ts` and `fake-mac`, which assert the argv).
- **Cost.** Small, and it removes a plausible e2e false positive.

### D10. Recommendation: one pipeline, always on, two tiers, in three phases

**Phase 1: make the existing file trustworthy.** Small; no change to the oracle.
1. A launch record: pid, version and build, macOS, boot session, connected display count. Add `seq` per launch and sub-second `time` to every record.
2. A bounded flush on quit (D5).
3. A cap within the day, and a dropped-records marker after a write failure (A.3 #2, #6).
4. An open `Category`/`Level` decode (L11).
5. `koko log --since/--level/--grep`, reading newest first (D6). `--follow` can come in phase 2.
6. Test-runner subsystem and `process ==` predicates (D9).

**Phase 2: every category and every level.**
1. Fix the two `.public` leaks (A.3 #9).
2. Route every bare `Logger` through `EventLog` with a process-wide sink (D1, choice B).
3. Write `.info`/`.debug` always, into the `debug-*` tier (7 days, 250 MB, 50 MB/day cap) (D2, D7).
4. Add the effects line and dispatcher outcomes (D4).
5. Add `koko log --follow`.

**Phase 3, owner decision: the private part.** A `private` field, printed only with `--private` (D3).

No verbose switch: always-on beats a switch you forget to flip before the bug. Keep a switch only for future per-AX or per-move tracing.

**Costs:**
- About 45 call sites in 19 files rewritten into public and private strings, each with a privacy review.
- `EventLogFile` gains tiers, the in-day cap, a kept-open fd and the flush.
- `EventLogRecord` gains three fields and open enums. `KokoCommand` gains filters and a clock.
- Disk: about 5-12 MB/day, or 35-85 MB for 7 days of debug, plus a few MB for 30 days of notice.
- Docs: amendments to SW-28 (the file and, in phase 3, the private field), `persistence-and-recovery.md` "Event log", `cli.md` "koko log" and the `koko log` help.
- Tests: `EventLogFileTests`, `EventLogTests`, `EventLogRecordTests`, `EventLogLineTests` (new effects line), `KokoCommandTests` (filters, time format), and a new quit-flush test at Engine/AppDelegate level.
- Risk: a 30-day history of titles on disk, but only if phase 3 is accepted.

### D11. What changes for the e2e oracle, the spec and the tests

- **e2e events oracle.** It reads `log stream` (`events.ts:119`), not the file, so file format changes (fields, tiers, private field) do not touch it.
  - It breaks if any existing `events` text changes. Keep `processed`, `hotkey`/`url`, `announce on` and `dropped park` byte-identical.
  - New `events` lines must avoid those shapes. They then parse as `other`, which no probe counts: `x5-events-log-counts.ts` counts only `processed` lines.
  - Routing other categories adds nothing to its stream, which filters `category == "events"`.
  - D9 adds `process == "KokoSpaces"` to its predicate; `run.test.ts` and `safety/fake-mac.ts` assert the argv.
- **Spec.** `persistence-and-recovery.md:238-252` needs:
  - the categories in the file,
  - the levels and the tiers,
  - the fields and the time format,
  - the quit flush (it now says "a line still queued when koko quits is lost"),
  - the in-day cap,
  - the private field.
  `cli.md:80` and the command index row at `:13` need the new flags and the time format.
- **Tests.** The record's exact JSON is asserted at `EventLogRecordTests.swift:9-31`, and the CLI output to the second at `KokoCommandTests.swift:810-852`. Both change with the time format. Missing pipeline tests to add:
  - a write failure, and the dropped marker,
  - the exact 30-day boundary,
  - the in-day cap,
  - the quit flush,
  - an older reader that meets an unknown category,
  - one integration test showing an Engine `processed` line reaching the file. Today `EventLogTests` calls `EventLog` directly.

---

## Not checked

- Statements marked "from memory" above are not verified:
  - logd crash-safety of `os_log` lines,
  - the private-data profile,
  - `log collect` needing root,
  - Compression having no gzip,
  - whether test-runner volume shortens koko's own retention.
- The e2e false positive from test-runner lines (A.3 #10) follows from the code and the store contents. It was not reproduced in an e2e run.
- I did not identify which harness launched the 20+ sessions that wrote to the unified log but not to this folder (padding 30.0, a different settings folder). Their day files are elsewhere. Retention and loss figures here cover the installed app's folder only.
- The volume estimates for D2 come from the `#n` indexes, assuming about 110-200 B per line. Pointer-event rates during drags were not measured.

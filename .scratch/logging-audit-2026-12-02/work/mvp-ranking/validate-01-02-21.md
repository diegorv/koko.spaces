# Validation of logging-audit Issues 01, 02 and 21

Read: Issues 01, 02, 21; README (D1-D12); report sections 1, 2, 4.3, 5.4 A, 7, 8; work/persistence.md; work/01/discovery.md; work/02/discovery.md.
Code: `git diff 1af3eea8 HEAD -- Sources Tests e2e` and `git diff 62443f28 HEAD -- ...` are both empty, so every line number below holds at HEAD.
Live data (read-only): `koko log --json` (5,281 records, 2026-11-28 to 2026-12-02), `ls -l` of the koko folder, `log show --last 3d` for category `event-log`, and two Swift snippets in the scratchpad that check `Date.ISO8601FormatStyle`. No other `koko` command was run and no repo file was changed.

What today's day files hold (from `koko log --json`):
- 5,281 records: 5,163 `events notice`, 118 `socket notice`, zero `error`/`fault`.
- 3,234 records (61.2 %) share their second with another, at most 9 per second.
- 96 `#n quit` lines, 96 `#n` index resets; every reset follows a `#n quit` line. Between a quit line and the next run, no file record appears except the next run's own `url`/`announce` lines.
- 2 of 96 runs have a first kept line that is not `#0` (`#1 setAccordionPadding`, `#5 setAccordionPadding`); 89 runs start with `#0 setAccordionPadding`. One run's only kept first line is `#0 quit`.
- 706 `announce on <screen>` lines (529 follow an `activated` line, 72 a `switchToNumber`), each with its HUD text dropped.
- 0 socket failures; 32 user actions (`switchToNumber`, `sendFrontWindow`, `focusWindow`, `cycleZone`, ...) ended with `effects 0`, so no HUD and no reason.
- Folder `~/Library/Application Support/dev.diegorv.koko-spaces` is 0755; day files 0600; `state.json` 0644 with 6 `"title"` keys; busiest day file 329,892 B (2026-12-01).
- `log show --last 3d` for `category == "event-log"`: 0 lines, so no failed append in the store's window.

---

## Issue 01: seq, millisecond time, launch record, honest reader

### Claims

| Claim | Verdict | Evidence |
|---|---|---|
| Time is encoded to whole seconds | CONFIRMED | `Sources/KokoCore/EventLog/EventLogRecord.swift:41` (`.iso8601`) |
| 63 % of records share their second, up to 9 | CONFIRMED | Now 61.2 % of 5,281, max 9 |
| The drag's mouse-up and late resize (51 ms, 70 ms) "could not be ordered from the file" | WRONG | Those are `pointer` and quiet `observed` events, which are `.debug` (`Sources/KokoPlatform/Engine/EventLogLine.swift:58-59`) and never reach the file. The 51/70 ms came from the e2e `log stream`. Within one file, order is already yield order (one writer, `EventLogFile.swift:36-40`). Milliseconds give intervals and cross-source alignment, not ordering |
| A record has no run identity | PARTIAL | Runs can be split today by the `#n` index dropping (96 of 96 resets follow `#n quit`). What is truly missing is build, pid and boot. No log call anywhere carries `AppVersion` (grep for `wireText`/`shortVersion` in log calls: none). The `app` `launched` line is unified-only and has no version (`Sources/KokoSpaces/KokoSpacesApp.swift:111`) |
| Closed enums make `records(in:)` skip unknown values silently | CONFIRMED | `EventLogRecord.swift:10-21, 47-51`. Real impact needs version skew: `~/.local/bin/koko` links into `/Applications/koko.spaces.app/Contents/MacOS/koko`, so the reader and writer ship together. Skew happens only with a worktree or `.build` reader |
| A record whose `--json` encode fails is dropped | PARTIAL | True in code (`Sources/KokoCore/ReadModel/KokoCommand.swift:216`), but unreachable in practice: re-encoding a record that was just decoded (a Date and three strings) does not throw |
| One unreadable day file fails the whole command | CONFIRMED | `Sources/KokoPlatform/EventLogFile/EventLogFile.swift:73`, `KokoCommand.swift:204-207`. The realistic trigger is a prune removing a file between the list and the read at the first record of a UTC day. Rare |
| The `.iso8601` decoder reads fractional seconds | CONFIRMED | Swift snippet: decodes `…31.482Z` and old `…31Z` |
| The new reader reads old files and re-encodes unchanged | WRONG as written | `ISO8601FormatStyle(includingFractionalSeconds: true)` truncates. Decoding `…31.482Z` gives `1764238531.4819999`, which re-formats as `.481`. Measured: 496 of 1,000 ms values print 1 ms early after a decode and re-encode. Adding 0.5 ms before formatting gives 0 of 1,000. discovery 01 uses a `.125` fixture, which is binary-exact and hides this |
| The launch record is the first record of a run | CONFIRMED | Nothing writes to the file before `Engine(...)` at `KokoSpacesApp.swift:56`. The socket starts at :102-106, after it |
| `launch pid …` matches none of the oracle's shapes | CONFIRMED | `e2e/src/oracles/events.ts:38-41`. e2e never reads the day files (grep of `e2e/` for `events-`, `.jsonl` and `koko log`: none) |
| `settings <ok/new/set-aside>` needs a `load` outcome | CONFIRMED | `Sources/KokoPlatform/Settings/LiveSettingsFile.swift:43-86, 47-53, 142`. Gap: the hotkeys-replaced and variants-ignored paths (:59-81) would report `ok`, so the field misses the likelier partial-loss cases |
| state.json is read only after trust | CONFIRMED | `Engine+Launch.swift:26-31`; `Engine+RuntimeState.swift:16-29` |
| `readEventLog` cannot carry a per-file failure; `--category` takes only known names | CONFIRMED | `Sources/KokoCLI/KokoCLI.swift:32`; `Sources/KokoCore/Command/CommandParser.swift:500-505` |
| An unbundled `swift run` copy shares the folder (motivates `bundled`) | CONFIRMED | `Sources/KokoSpaces/KokoSpacesMain.swift:12` |

### Debug value: High for the launch record, Medium for ms time, Low for the rest

What becomes diagnosable from the file afterwards:
1. **Regression on the nightly channel.** "Switching broke this afternoon": the launch record names the commit that ran at that time. You can then tell whether a fix was in that build, or bisect. Today no build identity is in either sink.
2. **A run that did nothing.** After a re-signed nightly, Accessibility trust breaks and the Engine never launches (`Engine+Launch.swift:28-31`). The file shows nothing for that run today. With a launch record followed by no `#n` lines, the run, its build and the trust symptom are visible.
3. **Crash or reboot.** pid plus millisecond time lines the file's last records up with a crash report or a `log show` excerpt (still inside its ~10 h window). `boot <id8>` shows which run followed a reboot, which the owner's reboot tests need. `bundled n version unknown` marks a dev `swift run` copy that wrote into the real folder.

Milliseconds also give hotkey→processed latency and quit→relaunch gaps. `seq` mainly serves Issue 06's tier merge and shows a hole after a write failure. The reader fixes (open enums, skipped count, per-file read) guard against failure modes that cannot happen until Issues 05 and 06 add categories and levels.

### Cost

- Full Issue: 9 production files, about 160-180 lines:
  - EventLogRecord: open enums with custom Codable, `seq`, the encoder;
  - new `EventLogDayFile.swift`;
  - EventLogFile: Mutex and `readDayFiles`;
  - KokoCommand `log`;
  - KokoCLI;
  - KokoCommandHelp;
  - LiveSettingsFile outcome;
  - EventLogLine `launch`;
  - KokoSpacesApp.
- Tests: 5 test files, about 200 lines. That includes mechanical churn: every `…Z` fixture gains `.000`, every whole-record expectation gains `seq`, and the size-cap test's `lineLength` (discovery 01 step 2).
- e2e and oracle risk: nil. Day files are not read by e2e, and the launch line parses as `other`.
- Privacy: nil. pid, version, macOS and boot prefix are not sensitive.
- Disk: about +14 B per record (+7 %).
- Hot path: one Mutex around `yield`; formatting stays on the writer task.
- The launch line sits in the app target, which has no tests.

### Dependencies

None. Issue 01 blocks 05, 06, 16 and 21, but those links are soft: they come from sharing `EventLogRecord`, not from needing 01's behaviour.

### Minimal slice

- The launch record without `settings`: `launch pid version build commit bundled macOS boot`.
- The millisecond time, rounded half-up at encode so a decode and re-encode is stable. Test it with a non-binary fraction such as `.482`.
- `koko log` printing the milliseconds.

That is about 40 production lines and 50 test lines, plus the fixture churn. It leaves out:
- `seq`: add it with Issue 06, or in place of 02's gap line;
- the `settings` field: Issue 14 logs the settings outcome;
- open enums: land them with 05/06, which create the skew;
- per-file read and the skipped-lines count;
- the `--json` encode-failure count: drop it, the path is dead.

### What is wrong, overbuilt or missing

- **Wrong:** the drag evidence (above). The "re-encodes unchanged" round-trip fails with the obvious truncating style.
- **Overbuilt:** counting `--json` encode failures. Open enums and the per-file reader now, before anything new is written.
- **Missing:**
  - the rounding rule for milliseconds;
  - `docs/spec/cli.md:716` says arrangements' `savedAt` is "to the second as `koko log` prints it", which goes stale (Issue 20);
  - the `settings` field cannot express "hotkeys replaced" or "variants ignored".

---

## Issue 02: quit flush, gap line, in-day cap

### Claims

| Claim | Verdict | Evidence |
|---|---|---|
| `finish()` has no caller outside tests | CONFIRMED | `EventLogFile.swift:63-66`. The only callers are in `Tests/` (EventLogFileTests, EventLogTests, LiveCommandSocketTests) |
| The file is a local in `KokoSpacesApp.init` | CONFIRMED | `KokoSpacesApp.swift:33`. It stays alive through `EventLog` and the Engine, so it is not deinit'd early |
| Quit path: `applicationShouldTerminate` → `terminate(reply:)` → `replyToTermination` | CONFIRMED | `Sources/KokoSpaces/AppDelegate.swift:18-24`; `Sources/KokoPlatform/Engine/Engine+Termination.swift:16-26, 37-43` |
| Records still queued at exit are lost | CONFIRMED in code; impact today about 0 | The `#n quit` line is yielded at `Engine.swift:432`, before dispatch, waiting and persist (:474-480). 96 of 96 quits are in the file, and no file record follows a quit line within its run |
| The timeout line (:19) would almost always be lost | PARTIAL | It is a bare `termination` Logger (`Engine+Termination.swift:9, 19`), so it never reaches the file today. The loss is real only after Issue 05 routes it |
| A failed append goes to the bare `event-log` Logger; the record is lost with no count | CONFIRMED | `EventLogFile.swift:107-109`. No such line in the store over the last 3 days |
| The public error text holds the home path | CONFIRMED | `:104` (`NSFilePathErrorKey`), `:108` (`privacy: .public`) |
| Prune runs only on a new day; no in-day cap; oldest first, the noisy day too when it alone is over | CONFIRMED | `:102, :106, :127-131`. The spec (`docs/spec/persistence-and-recovery.md:252`) already says the size limit "also applies to the last remaining file" |
| No way to make a write fail in a test | CONFIRMED | `:103-105` call `open` and `write` directly |
| (discovery) A failed `open` gives code 512, not the errno | CONFIRMED | `:104` throws `CocoaError(.fileWriteUnknown)` |

### Debug value: Low on its own, Medium as an enabler for 05 and 06

1. **Quit hangs or windows are not restored at quit (after Issue 05).** The `quit restores unfinished at the timeout` line, any effect failures from the quit restores, and the state-write result are logged in the last milliseconds before the reply. Only the flush keeps them. Today none of these lines reaches the file anyway.
2. **Disk full or permission loss.** The gap line says how many records are missing, why, and since when. `seq` from Issue 01 already shows the hole; the gap line adds the reason and the time.
3. **Runaway notice loop** (display flapping, an activation ping-pong that changes `shown`). Without the cap, a day over 100 MB is deleted at the next UTC midnight together with all older days. The cap keeps the incident's head and the history. Today's busiest day is 330 KB, 300 times under the total cap, so this needs about 6 notice lines/s all day.

### Cost

- Production, 4 files, about 120-150 lines:
  - EventLogFile: writer seam, per-day byte count with a first-touch size read, capped flag, gap state, pending count, `finish() -> Int`;
  - Engine+Termination: a bounded flush on two reply paths, raced against the scheduler;
  - Engine init: the `flushEventLog` parameter;
  - KokoSpacesApp: the wiring.
- Tests: about 150 lines across EventLogFileTests and EngineDispatchTests, plus a run of VariantMirrorRecoveryTests and EngineQuitSavesArrangementTests. The never-returning flush needs the continuation-gate pattern.
- Quit worst case grows from 3 s to about 4 s.
- e2e risk: nil.
- Privacy: nil (the gap line carries a code and a time).
- Disk: better bounded.
- Hot path: one integer add per append.

### Dependencies

"None" is technically right. In practice the flush only pays once 05 routes the termination and effects lines, and the cap only pays once 05/06 raise volume. Issue 06 needs its own 50 MB/day cap, so the cap code could be born there.

### Minimal slice

The bounded quit flush on both reply paths, landed with or just before Issue 05, about 60 production and 60 test lines. It leaves out:
- the gap line: `seq` covers the hole, and a code worth logging needs `errno` captured at `open`;
- the in-day cap: build it in 06 as a parameter both tiers use.

### What is wrong, overbuilt or missing

- **Overbuilt for a first cut:** the gap line and the cap guard failures not seen in 5 days of files or 3 days of the store.
- **Missing:**
  - capture `errno` at the failed `open` (`:103-104`), or `<code>` is 512 for the likeliest failure;
  - the `.terminateNow` path when `AppDelegate.engine` is nil (`AppDelegate.swift:21`) skips any flush (trivial, engine is always set);
  - a crash or SIGKILL is still unflushed, by design (L5).

---

## Issue 21: the day files keep the private part

### Claims

| Claim | Verdict | Evidence |
|---|---|---|
| The private part goes to the unified log only; the record gets `publicPart` | CONFIRMED | `Sources/KokoPlatform/EventLogFile/EventLog.swift:26-29, 34` |
| `EventLogRecord` has no field for it | CONFIRMED | `EventLogRecord.swift:23-27` |
| HUD text is dropped from the file | CONFIRMED | `Sources/KokoPlatform/HUD/LiveHUD.swift:52-53` (private, separator `": "`). 706 announce lines in the files carry none of it |
| The socket's typed selectors, messages and choices are dropped | CONFIRMED | `Sources/KokoPlatform/CommandSocket/CommandLogLine.swift:38-50, 267-278` |
| Day files are 0600, the folder 0755, state.json already holds titles | CONFIRMED | `EventLogFile.swift:103`; `ls -l`: folder 0755, state.json 0644 with 6 `"title"` keys |
| Test sites that flip by D1 | CONFIRMED | `Tests/KokoPlatformTests/EventLogTests.swift:22`; `Tests/KokoPlatformTests/LiveCommandSocketTests.swift:200` |
| The spec says "the line's public part only" | CONFIRMED | `docs/spec/persistence-and-recovery.md:252` |
| Nothing here needs 05 | CONFIRMED | |
| Blocked by 01 | PARTIAL: soft | Both add an optional field to the same struct, so it is a merge, not a dependency. Interaction: 21's "`--json` without `--private` omits the key" forces `koko log --json` to keep re-encoding records. So 01 must fix the ms drift by rounding at encode, not by echoing raw lines |

### Debug value: High per unit of work

1. **A user-visible refusal.** "I pressed ⌃⌥⌘4 and nothing switched." Today the file has `hotkey switchToNumber 4`, `#n switchToNumber 4 … effects 1`, `announce on AW2724HF`. With 21 the HUD text is there too: `No workspace 4`, `Finish build mode first (⌃⌥⌘M)`, `No koko window has the keyboard`, `No other display`, `No zone 3`, `Already first`. The HUD texts are in KokoCore's `.announce` effects.
2. **"Why did Safari jump?"** Rule and seat announces such as `<app> went to zone 2 (seat) of <workspace>`, `<app> moved to <display>` and `<app> brought into <workspace>` name the app and the target. Activation switches (529 of 706 announces) record which workspace was shown by name.
3. **An agent's `koko` command that failed or acted on the wrong thing.** The typed selector, the message and the choices sit beside the public `-> <code>`. Debug-menu probe results, which go only to the HUD (report C.4), also become persistent.

Limit: it covers only the reasons koko already shows on the HUD or returns to the CLI. The 32 `effects 0` user actions in the files had no HUD; those silent refusals need Issues 10 and 11.

### Cost

- Production, 5 files, about 35-45 lines: EventLogRecord (an optional field), EventLog (one argument), CommandParser (the flag on `log` only), KokoCommand `log` (print or strip), KokoCommandHelp.
- Tests: about 80 lines; two existing tests rewritten, 4-5 new ones.
- Docs: SW-28, the persistence spec :252, `cli.md` "koko log".
- e2e risk: nil; the unified log is unchanged.
- Disk: negligible. Only announce (~140/day) and socket lines carry a private part.
- Hot path: none.
- Privacy (owner-decided, D1):
  - a 30-day 0600 history of workspace names, app names or bundle ids, typed selectors and HUD texts;
  - Time Machine backs it up;
  - `koko log --private` output pasted into agent sessions carries it.
  - The folder is 0755, so the 0600 file mode is the only guard.

### Dependencies

01 is soft (above). It can land first or alone.

### Minimal slice

The whole Issue is already minimal. If cut further: the record field plus the `EventLog` change alone persist the data (the value is on disk from that day on), and `--private` printing can follow. Do not split it, though: without `--private` the data is only readable with `jq` on the raw files.

### What is wrong, overbuilt or missing

- **Missing:**
  - `Sources/KokoCore/ReadModel/KokoCommandHelp.swift:126` ("public parts only") and the `koko log` usage line are not in the Issue's file list;
  - the HUD line's unified separator is `": "` and the record does not keep it, so `koko log --private` prints `announce on X | <text>` while `log stream` shows `announce on X: <text>`. Cosmetic; say so in the spec.
- **Nothing overbuilt.**

---

## Ranking for a minimal first cut (these three Issues)

1. Issue 21 whole: High value, about 40 production lines, no e2e risk, no dependency in practice.
2. Issue 01 slice: launch record (no `settings`) plus the millisecond time with half-up rounding. High value, about 40 production lines plus fixture churn.
3. Issue 02: defer. Bring the quit flush with Issue 05 and the cap with Issue 06. Drop or shrink the gap line in favour of `seq`, with `errno` captured.

Not checked:
- the launch line live, which needs a relaunch;
- how AppKit's exit races the writer task;
- whether the nightly updater quits through `applicationShouldTerminate`;
- the crash-report timestamp precision, from memory.

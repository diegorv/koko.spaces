# Validation of logging-audit Issues 05, 06 and 20

Checked at HEAD 4d54cba0. `git diff 1af3eea8 HEAD -- Sources` and `git diff 62443f28 HEAD -- Sources` are both empty, so the Issues' line numbers still apply. Read-only. I ran `koko log --last 100000 --json` once and two `/usr/bin/log show --last 24h` queries filtered to `subsystem == "dev.diegorv.koko-spaces" AND process == "KokoSpaces"`. The outputs are in this scratchpad (`all.jsonl`, `unified.ndjson`).

## What the logs hold today

Day files (`koko log`):
- 5,287 records from 2026-11-28 to 2026-12-02, 1.07 MB, about 202 B per record.
- Every record is `notice`. 5,169 are `events` and 118 are `socket`. There are no `error` or `fault` records.
- The `#n` indexes, split into 96 runs, show about 12.7k-56k handled events a day. Of these, 1.1-2.9 % were kept. The report says 2-4 %; same order.

Unified log:
- A `--last 24h` query returned lines from 10:20 to 18:16 local only, so the store held about 8 h. That confirms the "about 10 h" figure.
- Non-`events` lines in those 8 h:
  - 56 `effects` errors;
  - 41 `app` `launched`;
  - 40 `trust` lines;
  - 24 `termination` lines;
  - 80 socket lifecycle lines (`listening` and `stopped listening`).
- All 2,080 `events` lines in the store are `Default`. No `.debug` line is stored, so quiet events exist nowhere after the fact. L2 is confirmed.
- Effect failures by kind and code:
  - 38 × `focus … (com.google.Chrome): AccessibilityError 0`. The 0 is the case index from builds before b78e571e, which landed today at 17:12.
  - `-25204` × 8 and `-25200` × 6, from Unity and love2d.
  - `1` × 4 (the case index before the fix).
  - No `CancellationError`.

## The bare-Logger count

`grep -rn "Logger(subsystem" Sources` finds 20 declarations. Without the one inside `EventLog.swift:17`, there are **19 declarations in 18 files and 19 categories**. `Engine+RuntimeState.swift:10-11` holds two of them. `socket` already exists in `EventLogRecord.Category`. CONFIRMED.

Calls on those loggers:
- 43 calls written in the code (42 without `event-log`): 24 `.error`, 18 `.notice`, 1 `.debug`.
- With the three helpers counted per caller, there are 50 sites that produce a line:
  - `LiveSettingsFile.log`: 3 callers;
  - `Engine.log` (runtime state): 4 callers;
  - `reportMirrorProblem`: 3 callers, including `Engine+Settings.swift:309`, which the Issue's table does not name.
- The report's "about 45" holds. `work/persistence.md` splits them as "24 error, 18 notice, 1 debug, 2 .log". Its "2 .log" matches no call, since no `logger.log(` exists. It probably counted the two helpers. A nit.

---

## Issue 05: route every Logger through EventLog

### Claims checked

| Claim | Verdict | Evidence |
|---|---|---|
| 19 bare `Logger`s in 18 files, never in the day file | CONFIRMED | grep above. `EventLog.swift:33-34` writes only through its own `file`. Only `KokoSpacesApp.swift:34, 105` give one |
| Site table (app, url, settings, launch, hotkeys, setup, mouse-tap, boot-session, pointer, login-item, runtime-state/bar-snapshot, variant-recovery, observing, termination, effects, trust, socket ×12, event-log), with their levels | CONFIRMED | Every line number matches, for example `EffectDispatcher.swift:78, 233, 287`, `LiveCommandSocketServer.swift:65…320` and `Engine+RuntimeState.swift:138-144`. The table misses one caller, `Engine+Settings.swift:309` (`reportMirrorProblem`), which routing the helper covers |
| The socket server holds `EventLog(.socket)` as `requestLog`, but the lifecycle lines skip it | CONFIRMED | `LiveCommandSocketServer.swift:21, 29, 50`, with a file at `KokoSpacesApp.swift:105` |
| P1-63: the failure line has no duration | CONFIRMED | `EffectDispatcher.swift:249-290`. No clock is read |
| P1-63: a `CancellationError` reads as an AX failure | **WRONG** | `:285-288` prints `String(describing: type(of: error))` as public. A cancellation reads `CancellationError 1`, never `AccessibilityError`. `AccessibilityWorker.swift:141, 161` throw a plain `CancellationError`, and nothing re-wraps it. Only the code `1` means nothing |
| P1-67: the re-park cap notice repeats on every observation | PARTIAL | `:139-141` calls `reparkCapped` on every observation, but only while the window has 3 re-parks within 60 s. After that, 3 more re-parks run. For a window that keeps escaping it is nearly every observation (a window-list check every 2 s, `Engine+Observing.swift:47`). None in today's 8 h |
| P1-70: "seen at its park point" repeats on every observation | CONFIRMED | `Engine.swift:216-220, 509`. None in today's 8 h |
| P2-13: the archive notice has the path private | CONFIRMED | `Engine+VariantRecovery.swift:63-64` |
| Readers of `effect not carried out` | CONFIRMED | `scripts/smoke/unplug.py:111`, `docs/manual-checks.md:63, 78`, `skills/koko/SKILL.md:121` |
| Public values that need Issue 04 before routing | CONFIRMED (partly) | Several values are logged public today: the socket path, which is under the home folder (`:65, :147`); error text (`:71, :320`, `TCCAccessibilityEntryResetter.swift:21`, `LaunchAtLogin.swift:54`); slot and profile names (`Engine+Termination.swift:33-34`). In today's store: "quit saved the arrangement of Alienware,built-in in profile home" |

### Debug value: **High**

It moves the only error-level lines koko writes into the file. Without it, after about 8-10 h the file has no error at all. Scenarios that become diagnosable from the day file:
1. **A window that did not come back, or a park that did not happen** (the slow-app-moves class). The file would show `#n switchToNumber 2 … effects 4` followed by `effect not carried out: restore of window 41 (com.unity3d.UnityEditor5.x): AccessibilityError -25204`, which means the app timed out. Today the file says only `effects 4`. The dispatcher and the Engine both run on the main actor (`EffectDispatcher.swift:19`), and one writer drains one stream. So the failure lands after its event in the file even without Issue 01's `seq`.
2. **koko did nothing for a while, or a bar click did nothing.** The file would show:
   - `trust` `Accessibility revoked; services stop` and `granted`;
   - `url` `dropped a switch URL while untrusted` (public prefix only);
   - socket `another server holds the socket, not listening`.

   Today these are gone the next morning.
3. **koko forgot my workspaces or settings after a relaunch.** The file would show `runtime state unreadable, set aside: <Type> <code>` or `settings unreadable, set aside` / `hotkeys in settings unusable, using the defaults: <reason>`. These are rare and conclusive. A similar case: a dead hotkey or a drag with no zones, from `CarbonHotkeyRegistry.swift:57` and `PointerService.swift:99`.

Smaller parts:
- `after <ms> ms`: Low-Medium. `-25204` already says "timed out", and Issue 01's millisecond time on the event line and the failure line gives the latency including the lane wait.
- `cancelled`: Low. The type name is already printed.
- The once-per-window dedup: protects volume more than it adds value.
- AC4 (the test subsystem in every category): zero value for the day file, since tests never write a file. It is unified-log hygiene for Issue 03.

### Cost

Whole Issue:
- About 22 source files plus `scripts/lint.sh`.
- About 150-250 lines of source and about 150-200 lines of tests, in 5-6 suites (`EventLogTests`, `EngineDispatchTests`, `CommandParserTests`, `KokoCommandTests`, the settings and boot loaders).
- Extra design pieces add more:
  - the D8 process sink: a `Mutex` static, plus a "set before use" ordering, plus a test-subsystem default;
  - the loaders returning their lines, so that Issue 01's launch record stays first.

Risks and volume:
- E2E and oracle risk: low. No `events` text changes, and the oracle reads `category == "events"` only.
- One real risk comes from the sink design itself. If the app ever logs before the sink is set, or the default is the test subsystem, koko's own lines would silently go to `.tests`.
- Volume: about 240 lines in 8 h on a heavy dev day (about 40 launches), so about 0.1-0.2 MB/day. Negligible.
- Hot path: none.
- Privacy: only the sites in the last row of the table above. Each has to move its value to the private part.

### Dependencies

- **01 is soft.** File order is already causal for main-actor lines. New categories can be added as cases of today's closed enum, and `CommandParser.swift:503` already accepts any `Category(rawValue:)`. Without 01 you lose the millisecond time, and an older `koko` binary would skip the new categories silently (L11). The CLI and the app ship together in the nightly.
- **04 is soft.** The two-part `EventLog.log(_:private:)` lets routing put each risky value in the private part at the same edit. 04 only matters if the owner wants the type/domain/code helper first.
- **Not listed, but real: 02's quit flush.** `Engine+Termination.swift:19` ("quit restores unfinished at the timeout") is logged right before `reply()`. It would almost always be lost from the file without the flush (`work/persistence.md` L4).
- **03 is not needed.** Tests can read a temp-folder `EventLogFile`, as `EventLogTests` does today.
- **D8 (the process sink) is not needed and conflicts with SW-16.** `docs/swift.md:46` says "no `static let shared` outside that root". Every routed class is built in `KokoSpacesApp.init` *after* `eventLogFile` (`:33` versus `:41-58, 47-51, 85, 90`). So an `eventLog:` parameter with a default of `EventLog(<cat>)` touches only the root's call sites, not the tests. That is the existing pattern of the Engine, the HUD and the socket server. The report's "about 40 initialisers" counts call sites in the tests that a default parameter avoids. The only site the root cannot reach is `SingleInstance` (the *second* process, before the app). The first process's `another copy asked koko to show itself` (`KokoSpacesApp.swift:95`) already covers it.

### Minimal slice (about 100-140 source lines and 3 tests, injection only)

1. Add `EventLogRecord.Category` cases (`.effects`, `.trust` and the rest) and `EventLog.with(_ category:)`, which keeps `file`.
2. On the Engine side, use `eventLog.with(...)`:
   - `effects` (`:287`, with the bundle id public per D5 and the error private);
   - `trust` (×2);
   - `termination` (`:19`, and `:33` with names private);
   - `runtime-state` and `bar-snapshot` (the helper);
   - `variant-recovery` (the helper, and `:63` with the path private).
3. Socket lifecycle through `requestLog`, with the path and error text private.
4. In the root: the `app` lines through an `EventLog(.app, file: eventLogFile)`, and the `url` drops through `Self.engine?.eventLog.with(.url)`.
5. Cheap and worth adding: `settings`, `hotkeys`, `mouse-tap` and `pointer` through a default `eventLog:` parameter that the root passes.

Tests:
- a failing restore writes one `.error` record with the prefix and the summary;
- `with(_:)` keeps the file;
- a trust edge reaches the file.

Left out:
- the D8 sink;
- the lint fence (add it when the last site is routed);
- AC4 (Issue 03's job);
- the P1-67 and P1-70 dedup: leave those two lines unrouted until the dedup is built, so a stuck window cannot flood the events tier before Issue 02's cap;
- `cancelled`, and optionally `after <ms> ms`;
- `boot-session`, `login-item`, `setup` and `launch`;
- the loaders' returned lines.

### What is wrong, overbuilt or missing

- **Wrong:** the P1-63 premise that a cancellation reads as an AX failure (see the table). The `cancelled` criterion and its test cost a test for no new information.
- **Overbuilt:**
  - the D8 process sink, which conflicts with SW-16 and adds an ordering hazard;
  - returning the settings and boot lines so they follow the launch record;
  - AC4, which belongs to Issue 03;
  - adding `event-log` to `Category` (discovery) although that line can never be in the file.
- **Missing:**
  - 02 as a dependency for the termination timeout line;
  - `Engine+Settings.swift:309` in the site table;
  - the SW-28 text, `skills/koko/SKILL.md:133` ("The `effect not carried out` lines are not in it") and `docs/spec/parking-and-rescue.md:97, :161`. These must change *in this Issue*, not in Issue 20. Otherwise the lint contradicts SW-28 ("Log with `Logger(subsystem:category:)`", `docs/swift.md:80`), and the skill steers agents away from the file the moment this lands;
  - `koko log --help` (`KokoCommandHelp`), which says "events|socket" and "notice lines … events … socket".
- **Coordination:** slow-app-moves 01 (`ready-for-agent`) edits the same catch, as the Issue already notes.

---

## Issue 06: debug tier

### Claims checked

| Claim | Verdict | Evidence |
|---|---|---|
| `.info` and `.debug` map to nil, and `log` returns before the file | CONFIRMED | `EventLog.swift:33, 39-46` |
| Debug producers today: the `processed` line of `activated`, `parkLanded`, `pointer` and quiet `observed`, and a successful socket read | CONFIRMED, and complete | `EventLogLine.swift:55-59` and `CommandLogLine.swift:71-77` are the only `.debug` producers through `EventLog`. Add the bare `EffectDispatcher.swift:233` once Issue 05 routes it. **No `.info` producer exists anywhere in `Sources`**, so D12 is moot today |
| Those lines exist only while `log stream` runs | CONFIRMED | 2,080 stored `events` lines in 8 h, all `Default` |
| One set of limits, pruned only at a new UTC day | CONFIRMED | `EventLogFile.swift:20-22, 102, 106, 115-132` |
| `read(folder:)` reads `events-*` only | CONFIRMED | `EventLogFile.swift:70-82` |
| `Level` is `notice`, `error` and `fault` only | CONFIRMED | `EventLogRecord.swift:17-21` |
| `koko log` parses `--last`, `--category` and `--json` | CONFIRMED | `CommandParser.swift:480-508` (`:507` is the return), `KokoCommand.swift:196-223` |
| About 2-4 % of events reach a file | PARTIAL | 1.1-2.9 % by my per-run count of `#n` |
| 5-12 MB a day | PLAUSIBLE, but it counts future lines | See the volume below |

### What the tier would hold if built alone

Quiet lines carry the kind and nothing else. `kind()` prints `activated`, `observed`, `parkLanded` and `pointer` with no pid, window or pointer phase (`EventLogLine.swift:110-113, 177`). So a debug record reads `#23556 activated queued 1 effects 0`. That gives three things: the cadence, the queue depth, and the effect count of every event between two kept lines. All the content listed in the Issue's table (rows of 07, 08, 11-19) has to be written by those Issues first.

### Debug value: **Low-Medium alone, Medium-High as the home for 07/13/15/19 lines**

Scenarios that become diagnosable:
1. **Feedback loops and event storms.** Examples: an activation ping-pong between koko's focus and an app, or an observation storm. Hundreds of `activated … effects 1` or `observed` lines a second with a growing `queued` show the loop and its start time. Today only the `#n` gap between two kept lines hints at it.
2. **"koko lagged at 14:05."** The tier shows what filled the queue before the slow switch.
3. **"Something moved my window without a switch."** A quiet `observed … effects 2` (re-parks) or `activated … effects 1` shows that koko acted, though not on which window. Issue 07's level rule, which keeps effectful `activated`, `parkLanded` and `pointer` lines at notice, gets most of this without the tier. Its `effects of` line names the windows.

### Cost

- Files:
  - `EventLog.swift`;
  - `EventLogFile.swift` (tier choice, per-tier limits, an in-day byte cap, reading both tiers);
  - `EventLogRecord.swift` (`Level` and `seq`);
  - `CommandParser.swift`, `KokoCommand.swift` (the merge), `KokoCommandHelp.swift`;
  - possibly `KokoCLI.swift`, since `read(folder:)` returns one blob today.
- Size: about 150-250 lines of source and about 150-250 lines of tests (routing, retention, merge, parser, output).
- E2E risk: none. The unified-log writes are unchanged, and the oracle reads `log stream`.
- **Volume, from the code and today's counts:**
  - debug records a day = handled minus kept, about 12.6k-55k;
  - one record with `seq` and a millisecond time is 127-142 B (`#23557 observed queued 1 displays same effects 0` is 142 B);
  - that gives **about 1.6-7.8 MB/day, or 11-55 MB for 7 days**, plus successful socket reads, whose count is unknown;
  - this is well under the 50 MB/day and 250 MB caps;
  - a runaway loop at 100 lines/s is about 1 GB/day, which is why the in-day cap is required.
- **Hot path:**
  - On the main actor, the `processed` string is already built for every event (`Engine.swift:427-433`). The tier adds a `Date()`, a struct and a `yield` per quiet event: microseconds.
  - Off the main actor, each record costs a new `JSONEncoder` plus `createDirectory`, `fileExists`, `open`, `write` and `close` (`EventLogFile.swift:97-105`). Drags send a `pointer` event per tap event when the queue is empty (`PointerService.swift:184-186`), so tens to about 100 records a second during a drag. That is acceptable but wasteful (estimate, not measured).
- **Reader:** `koko log --debug` would load and decode every file (`EventLogFile.swift:70-75`, `KokoCommand.swift:212`), up to about 400k records at the high end. Likely seconds (not measured).
- **Privacy:** the tier holds the same public content as the events tier today: display UUIDs and window keys.

### Dependencies

- **01 is hard for the merge, not for writing.** 63 % of records share a second, so interleaving two files needs `seq` or millisecond time.
  - Assign `seq` in the single writer task: yield order is file order, and no lock is needed.
  - Run boundaries can come from a `seq` reset, or from merging by time with `seq` as the tie-break, since runs never overlap. Writing the launch record into both tiers is one valid design, not a requirement.
- **02 is hard in substance only for the in-day cap.** A debug tier without a cap can fill the disk until midnight UTC. 06 can carry its own per-tier byte counter and marker line. 02's flush and gap line are soft.
- **21 is soft**, as the Issue says.
- **Reverse:** the Issue says 13, 15 and 19 are blocked by 06. That is soft too. Their `.debug` lines can reach the unified log first, as the Issue already allows for 07, 08, 11, 12, 14, 17 and 18.

### Minimal slice

1. `.debug` maps to a `debug` level. `info` can wait: no producer.
2. The writer picks `debug-` or `events-` by level, prunes per prefix (7 d / 250 MB at day creation, reusing `prune` with a prefix argument), and counts bytes per debug day, with one marker line at 50 MB.
3. `koko log --debug` reads both tiers and orders them by `seq` within a run (needs 01's `seq`).

Left out:
- `.info`;
- the launch record in both tiers;
- `--private`;
- the exotic merge cases;
- the events-tier cap (02).

A cheaper variant is debug records in the same `events-*` file with `level: debug`, hidden unless `--debug`: no merge and no `seq` dependency. It contradicts the owner's D2, and its debug volume would push the 100 MB cap down to roughly 15-20 days of notice history. I mention it only as the trade-off.

### What is wrong, overbuilt or missing

- **Wrong or weak:**
  - "every `.debug` line through an `EventLog`" means two producers today, and no `.info` line exists;
  - the 5-12 MB estimate includes lines other Issues have not written yet;
  - the hard "Blocked by 06" on 13, 15 and 19 is overstated.
- **Overbuilt for a first cut:**
  - the launch record written to both tiers;
  - `info` and D12;
  - `--private` applied after the merge;
  - a full test matrix for runs with no debug record.
- **Missing:**
  - the writer efficiency that `work/persistence.md` D8 and A.3 #5 recommend "before turning on the debug tier": keep the day's fd open and reuse one encoder;
  - newest-first reading or a `--since` (Issue 16 has it as P3), or `--debug --last 20` decodes about 400k records;
  - the fact that the tier alone holds kind-only lines, which the Issue does not state;
  - its own spec and help text. They are deferred to Issue 20; see below.

---

## Issue 20: docs and specs

### Claims checked

| Claim | Verdict | Evidence |
|---|---|---|
| M1: the spec and the comment say `.debug` is noise and not kept for "the launch …" | **WRONG** | Spec `persistence-and-recovery.md:242` reads "… or a landed park *that changed nothing*", and the same sentence keeps "any line where `shown` or the displays changed". The comment `EventLogLine.swift:50-53` puts "A line where `shown` or the displays changed is kept" first. Both match `level(for:)` (`:55-59`). The kept `launched` lines in the files are consistent. At most a wording clarification |
| M2: two `launched` lines | CONFIRMED | Spec `:252` "lifecycle lines (`launched`, `listening`)"; `KokoSpacesApp.swift:111` in category `app`, against the `events` line `#n launched` |
| M3: four incantations, no `process ==`, no `--level debug` | CONFIRMED | `docs/swift.md:81`; `docs/manual-checks.md:37, 63, 430`; `skills/koko/SKILL.md:124` (`--info`); spec `:242` |
| M4: e2e comments "unverified until live run 1" | CONFIRMED that they exist | `e2e/src/oracles/events.ts:78`, `e2e/src/fixtures/events.ts:105`. "Live runs parse real lines" was not checked |
| M5: "to the second" | CONFIRMED | Spec `:252`, `docs/spec/cli.md:80` |
| M6: the `events` category treated as koko's own | CONFIRMED | No process filter in any predicate |
| SKILL says the failure lines are not in the file | CONFIRMED | `skills/koko/SKILL.md:133` |
| SW-28 says log with `Logger(subsystem:category:)` | CONFIRMED | `docs/swift.md:80` |

### Debug value: **Low**

Docs add no record to the day file. The one part with real after-the-fact value is the agent-facing text. Agents do the debugging, and `SKILL.md:121-133` tells them to use `log show --last 10m`, warns that macOS keeps lines only for hours, and says the failure lines are not in the file. Once 05 lands, that sentence sends an agent away from the only surviving copy.

### Cost

- 6-8 doc files: the spec, `cli.md`, `swift.md`, `manual-checks.md`, `SKILL.md`, the glossary and two e2e comment lines.
- About 100-200 lines of prose, no tests, no runtime risk.
- The real cost is re-verification. It waits on 4 Issues and D1-D12, and each answer can rewrite a paragraph.

### Dependencies

01, 02, 06 and 21 are hard only in the trivial sense that docs describe landed code. The structure is the problem:
- `docs/spec/README.md` defines the spec as *as-built*. Holding every update for a final Issue leaves the spec wrong for the whole run.
- It also leaves SW-28 contradicting 05's lint, and the skill misdirecting agents.

Each code Issue should update its own paragraph, help text and skill line:
- 01: "to the second" and the fields;
- 05: SW-28, `SKILL.md:133`, `parking-and-rescue.md:97, 161`, and the sentence at spec `:252` "Only the lines above go to the file";
- 06: the tiers paragraph and `cli.md` `--debug`;
- 21: the private field.

### Minimal slice

Fold the updates into 05 and 06 as listed. The standalone remainder:
- M2 (name the two `launched` lines);
- M3 (only if Issue 03 has not done it);
- M4;
- the glossary entry "Debug tier".

Drop M1. Keep "Decision note" only if D6 keeps `DecisionNotes`.

### What is wrong, overbuilt or missing

- **Wrong:** M1.
- **Sequencing:**
  - "Blocked by 01, 02, 06, 21" keeps the as-built spec wrong for the length of the run;
  - the SW-28 amendment is placed after 05 although 05's lint contradicts SW-28.
- **Missing:**
  - `docs/spec/parking-and-rescue.md:97`, the effect-line format that 05 changes with `after <ms> ms`;
  - `:161`, "log lines only (… categories `effects` and `observing`)";
  - the `koko log --help` text, which is code and belongs to the code Issues;
  - once 05 lands, `docs/manual-checks.md:63, 78` and `scripts/smoke/unplug.py:111` can read `koko log` instead of `log show --last 10m`. That removes their "run within hours" constraint.

---

## Not verified

- Write and read throughput of `EventLogFile` and `koko log` at debug-tier volume. Those are estimates from the code path.
- Debug-tier volume from successful socket reads (not in any store), and the drag-time pointer rate.
- Whether live e2e runs parse the Apple keys (M4).
- The report rows behind Issue 06's table (P1-12 … P2-42). Those lines do not exist yet.
- Multi-display: nothing here depends on a display. Nothing was checked on several.

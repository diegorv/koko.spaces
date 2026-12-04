# Validation of logging-audit Issues 15 and 16

Checked on 2026-12-02 against HEAD 4d54cba0. `git diff 1af3eea8 HEAD -- Sources` is empty, so the audit's line numbers hold. Paths: `P/` = `Sources/KokoPlatform/`.

Read: Issues 15 and 16 in full, the README, report sections 2, 5.4 E and G, the P2 rows they cite, 6.3, D1-D12 and section 8; slice notes `platform-accessibility.md`, `platform-windows-observing-displays.md` and `platform-command-socket-cli.md`; Issue 05 (because both Issues build on it); `late-first-window/issues/01` and `bug-audit-2026-12-02/issues/08`.

Live data (read-only):
- `koko log --category socket`: 118 records from 2026-11-28 to 2026-12-02. All are successful mutations (`-> ok`). There are 0 drops, 0 failures and 0 protocol mismatches.
- `koko log --category events`: 159 to 1,669 records a day. The `#<n>` indexes show that koko handled about 13k-56k events a day (2026-11-28: 39k, 11-29: 13k, 11-30: 56k, 12-01: 47k, 12-02: 44k). These are lower bounds, summed per launch.
- No day-file record contains a pid or a bundle id.
- `log show --last 12h`, category `effects`: 1,201 `effect not carried out` lines. Of these, 1,145 come from `swiftpm-testing-helper`, which is the test pollution of Issue 03. 56 come from the real `KokoSpaces` app:
  - 38 are `focus ... (com.google.Chrome): AccessibilityError 0`, two per e2e launch, across about 20 short-lived pids in the morning;
  - the rest are Unity park/restore timeouts (`-25204`, or `1` before the fix) and 6 `restore (org.love2d.love): -25200`.
- The morning lines predate b78e571e (17:12 local), so their code is the Swift case index. The slice note measured that `0` means `.failed(code: any)` and `1` means `.cannotComplete` or a `CancellationError`.

---

## Issue 15: Accessibility, window-list and display failure lines

### 1. Claims against the code

| ID | Central claim | Verdict | Evidence |
|---|---|---|---|
| (header) | The AX, window-list and display layers have no log call | CONFIRMED | No `Logger`/`EventLog` in `P/Accessibility/*`, `P/WindowSystem/*`, `P/Displays/*`, `P/Observing/*` |
| P1-72 | A failed step throws a bare AXError, and the step is lost. `activateApp` failure becomes `.failure` | CONFIRMED | `AccessibilityElement.swift:75-83` keeps only `firstFailure` and no step. `:123-125` folds "no running app" and "`activate()` returned false" into synthetic `-25200`. The error does reach a log today: `EffectDispatcher.swift:274-289` writes kind, window, bundle id and code, in a bare Logger. Since b78e571e the code is the AX code (`AccessibilityError.swift:17-24`). What is missing is the step, not the code |
| P1-73 | A window missing from the AX list throws `invalidUIElement`, the same as a dead element | CONFIRMED | `AccessibilityElement.swift:59-61` |
| P1-74 | Timeout or error becomes `notAnswering` with no reason, and the windows freeze | CONFIRMED | `AppAnswer+Reading.swift:10`; `WindowScan.swift:35-51`; the core skips the app at `WorkspaceState+Observed.swift:191` |
| P1-74 | "A cancelled scan reports `timedOut`" | PARTIAL | True at `WindowScan.swift:44-47`, but harmless to the core: the Engine drops a cancelled scan at `Engine+Observing.swift:80`. It matters only for where a line is written (see 2) |
| P1-75 | id 0, no layer and no frame are dropped by `compactMap` | CONFIRMED for the scan | `AccessibilityElement.swift:25-28`. id 0 and "not in the CG list" are one test today (`layers[0]` is nil). The watcher sites (`AccessibilityWatcher.swift:66-67, 103-107`) are watch skips, not scan drops |
| P1-76 | Non-timeout errors become nil, `apiDisabled` included | CONFIRMED | `AccessibilityElement.swift:149-154, 164-169, 87-91`. This also maps the routine `noValue` (-25212) and `attributeUnsupported` (-25205) to nil |
| P1-77 | Focused window: none, id 0 and an error look the same | CONFIRMED, one cause missing | `AccessibilityElement.swift:131-138`; `LiveWindowSystem.swift:166` (`try?`). The guard at `:164` (frontmost app did not answer, or no worker) is a fourth nil cause. The thrown error can be a `CancellationError` |
| P1-78 | Focus of a minimized window has no steps and "succeeds" | CONFIRMED | `AccessibilityPlan.swift:60-62`; `AccessibilityWorker+Windows.swift:61-67`. The row says `Y`, but the worker has no `EventLog`, so it needs Issue 05's sink |
| P1-79 | `AXObserverCreate` failure gives no watcher; `AddNotification` results ignored; no retry | CONFIRMED | `AccessibilityWatcher.swift:43, 51, 90`; `:68-69` marks a window watched regardless; `AccessibilityWorker.swift:50` |
| P1-80 | Cancelled calls are not marked (not opened by the audit) | CONFIRMED (opened now) | `AccessibilityWorker.swift:75` (dropped before its turn), `:81-83` (cancelled while running). Every read of a superseded or timed-out scan goes through this path |
| P1-81 | The plan chosen per effect is not recorded | CONFIRMED | `AccessibilityPlan.swift:20-35`; `AccessibilityWorker+Windows.swift:52` (`try?` on the current frame picks the same-display order) |
| P1-82 | An unreadable list drops the scan; the 2 s check skips a tick | CONFIRMED | `WindowListReader.swift:12-21`; `LiveWindowSystem.swift:30`; `Engine+Observing.swift:82-89, 152`. Marked `R`, but both drop sites are in the Engine, which already holds the file-backed `eventLog` (`Engine.swift:84`), so they are effectively `Y` |
| P1-83 | Entries missing a field are skipped; the on-screen list falls back to `[]` | CONFIRMED | `WindowListReader.swift:27, 33-43`. `PointerService.swift:174` (mouse-down) and `:203` (every drag frame and the mouse-up) read it |
| P1-84 | `CGGetActiveDisplayList` failure gives no frames for a restore | CONFIRMED | `LiveWindowSystem.swift:89, 176-182` |
| P1-85 | A screen with no UUID is left out; no screens gives `[]` | CONFIRMED | `LiveDisplayProvider.swift:17, 40, 43, 60-64`. Called on every observation (`Engine+Observing.swift:105`) |
| P1-86 | A reconfiguration scans with no record of which displays changed | PARTIAL | `LiveObservationTriggers.swift:65-67` yields a bare `.scan`. But the kept `#n observed ... displays changed shown [A:26 B:19] -> [A:19]` line already shows which display keys exist before and after whenever `shown` changes (seen in today's file), and Issue 08's P1-130 writes `display change: displays <a> -> <b> configuration <id>`. P1-86 duplicates most of that |
| P1-87 | sysctl failure gives start 0, read as "process gone" | CONFIRMED | `LiveWindowSystem.swift:186-193`; `WorkspaceState+WaitingPlaces.swift:66-70` |
| P1-88 | "One of seven guards" in `acceptForeground` | PARTIAL | `Engine+Observing.swift:29-43` has 2 guards with 4 + 7 = 11 conditions. They gate `confirmForeground` and `discardPendingFocus`. They do not drop the `activated` event, which is sent separately at `:93-97` |
| P1-89 | Superseded or revoked scans vanish | CONFIRMED | `Engine+Observing.swift:73, 78, 80`; `:131` |
| P2-06/07/08 | Why a scan ran, activation substitution, timing | CONFIRMED | Sites exist; `Engine+Observing.swift:68-98, 154-157`; `WindowScan.swift:8-14` ("not yet checked against many-window apps") |
| P2-24 | `AXValueCreate` nil skips the write | CONFIRMED | `AccessibilityElement.swift:114, 117` |
| P2-25 | `watchWindows` registration | CONFIRMED | `AccessibilityWatcher.swift:59-63`. Called after every successful read (`AccessibilityWorker+Windows.swift:15`), so it runs per app per scan |
| P2-26 | Remove results ignored | CONFIRMED | `AccessibilityWatcher.swift:82, 96` |
| P2-27 | Destroyed fallback unmarked | CONFIRMED | `AccessibilityWatcher.swift:116-120` |
| P2-28 | `SetMessagingTimeout` result ignored | CONFIRMED | `:26, :62` (Element), `:46, :88` (Watcher), `AccessibilityWorker.swift:77` |
| P2-29 | Session lock falls back to false | CONFIRMED | `LiveWindowSystem.swift:169-172` |
| P2-30 | Activation without an app dropped | CONFIRMED, line off | The guard is at `LiveObservationTriggers.swift:57` (`:60` is the nil-engine path). No pid exists to print, as the Issue's comment says |
| P2-31 | `?? 0` places a panel on the first screen | CONFIRMED | `PanelPlacement.swift:45` |

### 2. How often the failure paths run, and the flood risk

Scans are frequent:
- Every AX notification asks for one, `moved`/`resized` during a window drag included (`AccessibilityWatcher.swift:121-122` → `LiveObservationTriggers.swift:71` → `requestScan`).
- So does every app activation and focus change (`:109-117`), and every 2 s tick whose id set differs (`Engine+Observing.swift:154`).
- Each request cancels the scan in flight (`:73`).
- koko handled 13k-56k events a day this week, and a large share of them are observations.

So any row that writes per scan, per app per scan, or per mouse event is on a hot path. The failure itself is rare; the line is not, because a persistent condition repeats on every scan.

| Row | Path frequency | Dedup in the Issue | Risk |
|---|---|---|---|
| P1-72, P1-73, P2-24 | Per failed effect. The real desk had about 18 in 12 h, plus 2 per e2e launch | n/a | Low. A hung app can fail up to 5 steps per effect, and slow-app-moves Issue 01 retries for 30 s, so per-step lines multiply. Fold the steps into one line |
| P1-74 | Per app per completed scan while hung | On transition | OK, **if** the transition state ignores cancelled scans. The Issue lists `cancelled` as a reason value. Logged at `WindowScan`/`LiveWindowSystem`, every superseded scan would write "not answering (cancelled)" for every app and then "answering again": 2 × apps lines per drag burst. The slice note warned against this; the Issue drops the warning |
| P1-75 | Per app per scan | **None**, `.notice` "per scan with drops" | **Flood.** An app that always exposes an id-0 or unlisted AX window (not checked live) writes a notice on every scan. Needs dedup per (pid, counts) or the debug tier. The slice note had `.debug` per drop and a notice only for the unexpected no-frame case |
| P1-76 | Per attribute read (6+ per window per scan, plus the EUI read on every park/restore) | Once per (pid, code) | Bounded, but noisy: without excluding `noValue`/`attributeUnsupported`, nearly every app writes a line per pid. That is tens of lines per koko launch, and e2e launched koko 96 times in 5 days |
| P1-77 (error at notice) | Per scan of the frontmost app | **None** | A slow frontmost app (Unity) writes on every scan. `CancellationError` from superseded scans must not count as an AX error |
| P1-80, P1-89, P2-06, P2-07, P2-08, P2-25 | Per scan or per app per scan; tens to hundreds a second during a drag | `.debug` only | Debug-tier volume. P1-80 is the worst: one line per app per cancelled read. With D3's proposed 50 MB/day debug cap, a drag-heavy hour could fill it. Needs counting per scan, not per call |
| P1-82 | Every scan and every 2 s tick while failing | On transition | OK |
| P1-83 | Per scan (list) and **per mouse event** (on-screen list) | **None** | Flood while failing. Needs a transition |
| P1-85 | Per observation | **None** | Flood while failing (for example during wake). Needs a transition or a dedup on (k, n) |
| P1-84, P1-87 | Per restore; per app per scan | None | Low (near-zero failure odds), but dedup per pid for P1-87 |
| P1-79, P2-26, P2-28 | Per app or per window registration | Once per app | OK |

Hot-path CPU cost is negligible: a counter or a compare per item, and `EventLog.log` only on the failure path. The real costs are disk volume and signal-to-noise.

### 3. Debug value

What becomes diagnosable from the day file afterwards, which today leaves nothing:
1. "A window did not move, focus or raise." Today: nothing in the day file. After Issue 05: `focus of window 10 (Chrome): AccessibilityError -25202 after N ms`. With P1-72/73 that line also says which step failed (raise or activateApp, or "window not listed by pid, 7 windows"). The e2e run hit exactly this ambiguity 38 times this morning: Chrome focus failed with `.failed`, and the cause cannot be read. Today's 6 love2d `restore -25200` would show whether `setSize` or `setPosition` was refused, or whether `AXValueCreate` failed.
2. "A window is never tracked / never parked." `late-first-window` Issue 01 is open and unexplained. Three lines would split its candidate causes:
   - the app is `notAnswering` (P1-74);
   - the window is dropped as id 0, not in the CG list, or without a frame (P1-75);
   - the observer registration failed (P1-79), which is the lead that Issue tests.
3. "koko stopped reacting to window changes after a hang or a revoke." Shown by the app hang and recovery transitions (P1-74) and the window-list unreadable period (P1-82).

Rating: **High** for the effect-step, `notAnswering`, dropped-window and registration lines. The AX layer is where koko's core bug class lives (windows that do not move or are not tracked), and it writes nothing. **Low** for most of the remaining rows (P1-78, P1-80/81, P1-84-89, P2-06-08, P2-24-31): their paths either almost never fail or are debug-tier traces whose value per byte is low.

One value killer: **a pid alone cannot be mapped to an app after the fact.** The Issue says "Bundle ids and titles stay in the private field". The private field reaches the file only after Issue 21, and no day-file line maps pid to bundle today (checked: 0 matches). Before 21, or without D5(b) (bundle ids public in failure lines, the report's recommendation), `app pid 4312 not answering` does not say which app. The Issue does not cite D5.

### 4. Cost (whole Issue)

- **Files:** about 15. These are `AccessibilityElement`, `AccessibilityWatcher`, `AccessibilityWorker`, `AccessibilityWorker+Windows`, `LiveWindowSystem`, `WindowScan`, `AppAnswer+Reading`, `WindowListReader`, `LiveDisplayProvider`, `LiveObservationTriggers`, `PanelPlacement`, `PointerService`, `Engine+Observing`, the composition root, and the dispatcher summary. On top of those come a new log-on-change helper and an AXError name table.
- **Source lines:** about 500-800. The pid has to be threaded into the static `attribute`/`isSettable`/`windowID` helpers (none takes one), `run` needs an op label, and per-pid dedup state has to be kept on the worker threads.
- **Tests:** the main hidden cost. The acceptance criterion asks for "fakes for the AX element ... that fail each way". There is no AX seam: `AccessibilityElement` calls the AX C functions directly, and the only fakes (`FakeWindowSystem`) sit above `WindowScan`. Every AXError-per-step test therefore needs a new protocol over about 8 AX/AXObserver functions first, a few hundred lines of refactor plus tests. P1-74, P1-82, P1-88 and P1-89 can be tested cheaply through `FakeWindowSystem` (it already has `unavailableObservations`, `unavailableWindowIDReads`, `notAnswering` apps and `hungPIDs`).
- **E2E/oracle:** low risk if the prefixes are avoided; new `events` lines parse as `other`. The Issue is not blocked by 03, unlike the other Issues that add `events` lines (report 6.3).
- **Privacy:** pids, window ids and codes are public; fine.
- **Disk:** see 2. Fine for the events tier once the four missing dedups are added. The debug-tier rows need per-scan aggregation.

### 5. Dependencies

- **05: hard only for lines written inside the AX/Live* layer** (no `EventLog` there; D8's sink). It is not needed for:
  - P1-74 and P1-82 written at the Engine, which already holds the file-backed `eventLog` and sees only completed scans (so cancelled scans cause no false lines);
  - P1-72/73 carried as data in the thrown error and printed by the dispatcher's failure line. That line needs 05 to reach the file, so 05 is hard for this item's file reach, but the AX layer itself needs no sink.
- **06: soft.** Only the `.debug` rows need it, and they carry the least value.
- **Missing:**
  - 21 or D5(b), for app identity (see 3);
  - 03, which is soft (test pollution, and the rule that other events-line Issues follow);
  - coordination with `slow-app-moves` Issue 01, which is `ready-for-agent` and edits the same dispatcher failure path, adding per-attempt retry lines.

### 6. Minimal slice

About 150-250 source lines and 3 files of tests. It gives most of the value:
1. **Step and cause in the error, not a new line.** `AccessibilityError` carries the failing step(s) with their AXError codes, plus two causes of its own: `windowNotListed(count)` and `activateRefused(noApp | returnedFalse)`. Once 05 routes it, the existing `effect not carried out` line prints them. That is one line per effect, and the slow-app-moves retries reuse it. This covers P1-72, P1-73 and P2-24. Test the step loop as a pure function by injecting the per-step call.
2. **`notAnswering` transitions in the Engine** (P1-74). Compare `observation.apps` by pid across observations. Write `app <bundle> pid <p> not answering` / `answering again`, with the bundle public per D5(b). Leave the timeout/AXError reason for later; it needs `WindowScan` to return the error. Testable with `FakeWindowSystem`. No 05/06 needed.
3. **Window list unreadable** (P1-82), on transition, at `Engine+Observing.swift:82-89` and `:152`. Engine `eventLog`, fake-tested.
4. **First observer-registration failure per app** (P1-79, plus the `AXObserverCreate` code). Either surface it through the watcher's handler to the Engine, or wait for 05's sink. This is the evidence `late-first-window` asks for.
5. Optional: **dropped candidates per app** (P1-75), deduped on (pid, id0, notListed, noFrame) changes. `windowCandidates` would return counts alongside the candidates.

Left out: P1-76, P1-77, P1-78, P1-80, P1-81, P1-83 to P1-89 and all P2 rows. Of these, P1-86 is mostly covered by the existing `displays changed shown` line and Issue 08's P1-130. P1-80, P1-89, P2-06 to P2-08 and P2-25 are debug traces whose volume needs a design first.

### 7. Wrong, overbuilt or missing

- **Wrong:**
  - P1-74 lists `cancelled` as a not-answering reason. A cancelled scan is not an app failure and must update no transition state.
  - P1-88 says "seven guards"; there are 11 conditions in 2 guards, and they do not drop the activation.
  - P1-78 and P1-86 are marked `Y` though neither site holds an `EventLog`.
  - P1-82 is marked `R` though its sites are in the Engine (effectively `Y`).
  - "Bundle ids stay private" contradicts the recommended D5(b) and leaves pid-only lines until 21.
- **Missing:**
  - dedup or transition rules for P1-75, P1-77 (error), P1-83 and P1-85;
  - excluding `noValue` and `attributeUnsupported` from P1-76;
  - excluding `CancellationError` from P1-77;
  - a volume plan for the debug rows (count per scan, not per call), above all P1-80;
  - a link to slow-app-moves Issue 01;
  - an honest test plan: there is no AX seam today.
- **Overbuilt:** 26 rows in one Issue, most on paths that almost never fail. P1-86 duplicates Issue 08. P2-25 (a per-scan trace of watch registration) is cost without a question it answers.

---

## Issue 16: Socket server and CLI lines

### 1. Claims against the code

| ID | Central claim | Verdict | Evidence |
|---|---|---|---|
| (header) | Three request-time lines go through `requestLog`; lifecycle and failure lines use the bare logger | CONFIRMED | `LiveCommandSocketServer.swift:21, 240, 298-299, 302`; bare at `:65, 71, 105, 126, 131, 147, 155, 201, 206, 215, 317, 320` |
| (header) | The `koko` process has no log call | CONFIRMED | `KokoCLI.swift` (48 lines), `LiveCommandSocketClient.swift` |
| P1-54 | Header or body decode failure collapses to `.invalid` → "not request JSON" | CONFIRMED | `CommandRequest.swift:119-127`; drop at `LiveCommandSocketServer.swift:259-260`. The server then closes with no reply, so a version-skewed CLI prints "not responding" |
| P1-55 | `handled ... ok` is written before encode and send; failure lines are bare and name no command | CONFIRMED | `:296-299` before `:307`; `:317` (notice), `:320` (error). After 05 routes them, the write failure lands right after its own `handled` line, because answers are serial (`:97-101`, `await send`). The `handled` line's `wait`/`took` already shows when the client's 5 s deadline passed. So the case is mostly diagnosable after 05 |
| P1-58 | Start failures are bare errors with the path public; result dropped; `koko state` serves the stale file with exit 0 | CONFIRMED | `:62-107, 129-133`; `KokoSpacesApp.swift:106`; `KokoCommand.swift:63-72`. The existing texts already name the step and give `strerror` ("cannot bind the socket, not listening: ..."), so 05 alone puts the step in the file. 16 adds `.fault`, the errno number and the private path (04 already covers the path). The "relaunch while the old app holds the socket" scenario is weak: `SingleInstance` runs first (`KokoSpacesMain.swift:15`), and the quitting app unlinks the socket at the start of termination (`AppDelegate.swift:19` → `:115`) |
| P1-59 | Accept thread death is bare; the file stays; the CLI says "not running" | CONFIRMED | `:198-208`; the `defer` at `:187-191` closes but does not unlink; client `:31` → `.notRunning` |
| P1-60 | `setsockopt`/`fcntl` results ignored | CONFIRMED | `SocketCalls.swift:24, 31`; `LiveCommandSocketServer.swift:89, 249-252`. Odds near zero. The acceptance criterion's "the connection is dropped instead of read" is a behavior change |
| pipe errno | errno read after `close`/`unlink` | CONFIRMED | `:81-85` |
| P2-32 | `closed` merges EOF, `ECONNRESET` and read errors; `unknownPeer` hides errno | CONFIRMED | `:245, 276`; `CommandLogLine.swift:58-69`. `LOCAL_PEERPID` not checked |
| P2-33 | Selectors are all private | CONFIRMED | `CommandLogLine.swift:103-106` and the rest of `parts(of:)` |
| P2-34 | `EMFILE` repeats every 100 ms | CONFIRMED | `:209-218` |
| P1-56 | `notResponding` = 7 causes, `notRunning` = every connect errno | CONFIRMED | `LiveCommandSocketClient.swift:17, 26, 37, 42, 46, 49, 55` (7) and `:31`; `CommandTransportResult.swift:4-10`; `KokoCLI.swift:31` |
| P1-56 | `EventLogFile.write` is async and lost at exit | CONFIRMED | `EventLogFile.swift:58-60`; the writer is a `Task` (`:36-40`); the CLI calls `exit` at once (`KokoCLI.swift:36`) |
| P1-57 | Usage/help go only to stderr | CONFIRMED | `KokoCommand.swift:35-41`; `KokoCLI.swift:34-36` |
| P1-61 | `koko state` reads settings with `try?` | CONFIRMED, narrow | `KokoCommand.swift:181`. Only on the offline path (koko not running) |
| P1-62 | One text for six URL rejections; malformed `display=` becomes nil; nil engine reported as untrusted | CONFIRMED | `AppDelegate.swift:31-44` (`:34`, `:38`); `SwitchURL.swift:11-20, 28-32` |
| P3 filters | `koko log` has no `--since/--level/--grep` | CONFIRMED | `CommandParser.swift:478-506` |
| Tests | `LiveCommandSocketTests` reads an `EventLogFile` at `:200`; no CLI/app test target | CONFIRMED | `Tests/KokoPlatformTests/LiveCommandSocketTests.swift:200`; `Package.swift:41-47` |

### 2. Debug value

What becomes diagnosable afterwards that is not today:
1. "An agent said koko is not running or not responding while koko was up." Today the CLI side leaves nothing, and the server side shows a `handled` line only if the request got there. The `cli <cmd> -> not_running errno <e> / not_responding at <step>` record separates four causes: no socket file, a refused connection (dead accept thread, P1-59), a permission error, and a timeout or reply decode failure (version skew).
2. "A command was applied but the agent got not responding and retried." Mostly already diagnosable after 05: the `handled` line shows `wait`/`took` above 5000 ms, and the routed `could not write a reply` follows it. P1-55 makes it explicit.
3. "A pill click did nothing, or switched on the wrong display." The P1-62 reasons, above all `display ignored: malformed`.

Rating: **Medium-Low.** The CLI record is the only genuinely new information, and its bug class is uncommon. The server side wrote 0 failures and 0 drops in 5 days of day files. Most server rows (P1-58, P1-59 and the write-failure line) reach the day file through Issue 05 with their step and `strerror` text, so 16 adds levels and errno numbers. The P3 filters add no data: `koko log | grep` and `--json | jq` work today.

One risk to the headline case: bug-audit Issue 08's trigger is a sandbox that blocks the socket. That sandbox may also block the CLI's write into `~/Library/Application Support/...` (not checked; from memory, Claude Code's sandbox limits writes to allowed paths). The CLI record could be lost exactly where the errno matters most. For that case, the errno on stderr (bug-audit 08) is what the agent sees.

### 3. Cost (whole Issue)

- **Files:** about 12-14:
  - socket and CLI: `LiveCommandSocketServer`, `SocketCalls`, `CommandLogLine`, `CommandRequest`, `LiveCommandSocketClient`, `CommandTransportResult`;
  - commands and parser: `KokoCommand`, `CommandParser`, the `koko log` help text, `KokoCLI`;
  - log file: `EventLogFile` (a synchronous append);
  - URL handling: `AppDelegate`/`SwitchURL` (or wherever bug-audit 09 moves the gate).
- **Source lines:** about 400-600.
- **Tests:** about 400-600 lines, in `LiveCommandSocketTests`, `CommandLogLineTests`, `CommandParserTests`, `KokoCommandTests`, `EventLogFileTests` and new SwitchURL reason tests. `KokoCLI` and `KokoSpaces` have no test target, so the logic must sit in KokoPlatform/KokoCore with thin forwarding, and KokoCore cannot log (ADR-0002).
- **E2E:** low risk. Stdout, stderr and exit codes are unchanged, and `socket` lines are not parsed by the oracle. Noise risk: e2e's `waitReady` polls `koko ping` every 200 ms while koko starts (`e2e/src/drivers/koko.ts:390-399`), so "failures always" writes a burst of `cli ping -> not_running` per launch (96 launches in 5 days). `waitState` polls `state` every 150 ms (debug tier).
- **Privacy:** fine (argv, path and decode text are private).
- **Two writers:** the CLI as a second writer must respect Issue 02's in-day cap and would run `prune` when it creates a new day file. O_APPEND whole-line safety across processes is unverified.

### 4. Dependencies

- **01: soft.** Today's reader already decodes `category: socket, level: error`, so a CLI record can be written in today's format, and `seq` can be added when 01 lands. 01 does have to settle what `seq` and the launch record mean for a short CLI process.
- **05: hard only for the bare-logger server rows** (P1-58, P1-59, P1-60, P2-34). 05 itself routes those lines with their text, which delivers most of their value. It is not needed for P1-54, P1-55, P2-32 and P2-33, which go through `requestLog` and already reach the file, or for the CLI rows.
- **Missing:**
  - 06, for the criterion "successful `ping` and `state` in the debug tier only";
  - 21, for argv, URLs and decode text to be readable later;
  - an ordering note that **P2-34's throttle should ship with 05**: 05 routes the unthrottled `cannot accept` line into the day file, where `EMFILE` would write 10 lines a second;
  - a multi-display status line for P1-62's `display=` (the owner's rule for Issues).

### 5. Minimal slice

About 120-180 source lines and tests in `LiveCommandSocketTests` and `EventLogFileTests`. It needs neither 01 nor 05:
1. **CLI transport failures (P1-56).**
   - The client returns its cause: connect errno, or the `notResponding` step with errno or decode failure. It returns it either as a payload on `CommandTransportResult` (coordinate with bug-audit 08, which changes the same type) or as a side value.
   - `KokoPlatform` gains a synchronous `EventLogFile.appendNow(_:folder:)`, reusing `append`'s O_APPEND write.
   - `KokoCLI` forwards one `cli <command> -> <outcome>` record, category `socket`, level `.error`, for transport failures only.
   - The tests already have a temp socket path and a client helper. They can cover: no file (ENOENT), a stale file (ECONNREFUSED), a server that closes, and a server that replies with garbage.
2. **Reply loss (P1-55).** Write `handled` after `send`, or follow it with `? reply not sent <command> <encode/write> errno <e>` through `requestLog`. About 15 lines, testable with the existing failing-write setup.
3. Optional: **P1-54 decode reasons.** `Decoded.invalid(reason)`, about 30 lines. This is what makes version skew readable.

Left out:
- P1-57 (usage/help: the caller sees stderr at the time) and P1-61 (offline path only);
- P1-58, P1-59 and P1-60 beyond 05's routing;
- P2-32 (peer pid unverified) and P2-33;
- the P3 filters, which are ergonomics, not data;
- P1-62, which belongs with the app shell (Issue 17) and bug-audit 09's trust-gate move.

### 6. Wrong, overbuilt or missing

- **Wrong or overstated:**
  - P1-58's motivating scenario: `SingleInstance`, and the unlink at quit start, make "another server holds the socket" unlikely.
  - P1-55's "client prints not responding for a desk change that happened" is already readable from `handled`'s `wait`/`took`, plus the routed write-failure line after 05.
- **Overbuilt:**
  - the P3 `--since/--level/--grep` filters bundled into a logging Issue;
  - P1-60's behavior change;
  - P1-57 "per call" records;
  - P2-32's peer pid, which rests on an unchecked constant.
- **Missing:**
  - the 06 dependency;
  - the P2-34 / 05 ordering;
  - the sandbox caveat for the CLI write;
  - dedup of repeated identical CLI failures (the e2e startup polling);
  - the multi-display line for `display=`.

---

## Not verified

- I did not check live whether any app routinely exposes id-0 or CG-unlisted AX windows, so the P1-75 flood depends on that being common. No AX script was run.
- Unchecked:
  - whether a Claude Code sandbox blocks the CLI's write to Application Support;
  - O_APPEND atomicity for two writers;
  - `LOCAL_PEERPID`.
- How many of the 13k-56k daily events are observations is inferred, not counted. Debug `observed` lines are not persisted.
- The morning's Chrome `focus ... AccessibilityError 0` failures are read as `.failed(code: any)`, using the case-index mapping the slice note measured. Their real AX code is not in any log.

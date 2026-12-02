# Logging audit 2026-12-02: how logs persist, and what is silent

Sources: the 25 slice notes and two cross-cutting notes in [work/](work/), each checked against the code in this checkout (HEAD 176a18c1). No file under Sources/, Tests/, docs/ or e2e/ was changed.

## 1. Summary

- koko writes two sinks: the unified log (`dev.diegorv.koko-spaces`; notice lines are kept about 10-16 h, `.info`/`.debug` are not kept at all) and its own day files (`events-YYYY-MM-DD.jsonl`, 0600, 30 days / 100 MB). `koko log` reads only the day files.
- Only the public part of lines in categories `events` and `socket` at notice or above reaches a day file. That is about 2-4 % of the 14k-55k events a day.
- About 45 bare `Logger` calls in 19 categories never reach a file. These include every effect failure (44 in 10 h), trust, quit, settings, state.json, the AX layer and the socket lifecycle.
- The per-event Engine line is a count. It has no effect list and no reasons. `activated`, `pointer`, `parkLanded` and quiet `observed` lines are `.debug` unless `shown` changed, so they are never kept.
- KokoCore cannot log (ADR-0002), and nothing carries its reasons out. Hundreds of refusals and choices read as `effects 0`. `invariantViolations()` runs only in tests.
- The Accessibility, window-list, display, settings-window, build-panel and name-prompt code has zero log calls. The `koko` CLI process logs nothing.
- The pipeline has these defects:
  - nothing flushes the day file at quit;
  - there is no cap inside a day;
  - a failed write leaves no mark in the file;
  - `koko log` silently skips lines whose category or level it does not know;
  - tests write 89 % of the subsystem's lines into the real unified log.
- After deduplication there are 164 P1, 96 P2 and about 115 P3 gaps. 229 cited sites were opened, 1 claim was dropped and 8 were corrected (section 5.1).

## 2. How logging works today

### 2.1 Flow

1. A caller has either an `EventLog` (Sources/KokoPlatform/EventLogFile/EventLog.swift) or a bare `os.Logger`.
2. `EventLog.log(level:_:private:separator:)` writes to the unified log, with the public part `.public` and the optional private part `.private` (EventLog.swift:21-31).
3. The same call hands an `EventLogRecord(time, category, level, text: publicPart)` to the shared `EventLogFile`, but only when:
   - the EventLog has a file; only the two in KokoSpacesApp.swift:33-34, 105 do, `events` and `socket`;
   - and `recorded(level)` is not nil. `.info` and `.debug` map to nil (EventLog.swift:39-46).
4. `EventLogFile` is an unbounded AsyncStream with one writer task. For each record, `append` (EventLogFile.swift:93-111) does the following:
   - encodes the record with a new `JSONEncoder` (`.iso8601`, to the second);
   - creates the folder and checks whether the day file exists;
   - opens the file with `O_APPEND|O_CREAT`, mode 0600, writes and closes;
   - prunes only when it created a new UTC day file. Prune removes files older than 30 days, then the oldest while the total is over 100 MB (:117-132).
5. A failed append goes to the bare `event-log` Logger and the record is lost (:107-109).
6. `koko log` (KokoCommand.swift:200-225) concatenates every day file, decodes each line with `try?` against the closed enums `Category {events, socket}` and `Level {notice, error, fault}` (EventLogRecord.swift:10-21, 47-51), and prints the records.

### 2.2 Who writes to the file today

| Writer | Line | Category / level |
|---|---|---|
| Engine.swift:427-433 | `#<n> <kind> [not connected] queued <q> [displays changed/same] [shown [..] -> [..]] effects <k>` | events, notice or debug per `EventLogLine.level` (EventLogLine.swift:55-73) |
| HotkeyService.swift:139 | `hotkey <kind>` | events, notice |
| AppDelegate.swift:42 | `url <kind>` | events, notice |
| EffectDispatcher.swift:131, 135 | `dropped park of window <k>: <reason>` | events, notice |
| EffectDispatcher.swift:228, 232 | `movePointer skipped/…` | events, notice |
| LiveHUD.swift:52 | `announce on <screen>` (HUD text private) | events, notice |
| LiveCommandSocketServer.swift:240, 298, 302 | `? dropped …`, request `handled` lines, protocol mismatch | socket; a successful read is `.debug` |

All other lines (about 45 calls) are bare `Logger` calls in 19 categories:
- `effects`, `trust`, `termination`, `observing`, `runtime-state`, `variant-recovery`, `settings`, `launch`, `app`, `url`;
- `socket` (the lifecycle lines);
- `hotkeys`, `mouse-tap`, `pointer`, `bar-snapshot`, `login-item`, `setup`, `boot-session`, `event-log`.

They live only in the unified store.

### 2.3 What is lost (verified)

| Loss | Where | Effect |
|---|---|---|
| L1: other categories | 19 bare Logger categories | 44 `effects` errors, 41 `trust` and 24 `termination` lines in 10 h. None is in a file, and all are gone after about 10-16 h |
| L2: `.info`/`.debug` | EventLog.swift:39-46 | Activations, landed parks, pointer events and quiet observations are kept only while `log stream` runs |
| L3: the private part | EventLog.swift:32 | HUD text, refusal messages and names, which carry most refusal reasons |
| L4: no flush at quit | `finish()` (EventLogFile.swift:63-66) has no caller. The file is a local in KokoSpacesApp.swift:33 | Records still queued at exit can die. Measured: 94 of 94 relaunches follow a `quit` line, so this is a tail risk |
| L5: crash | in-memory stream | Lost by design |
| L6: reducer trap | Engine.swift:417-433 builds the line after `state.handle` | A trap leaves no line for its event |
| L7: write failure | EventLogFile.swift:107-109 | No count, no gap marker. The public error text holds the home path |
| L8: cap | EventLogFile.swift:102, 106, 123-131 | No limit inside a day. The size loop can delete the newest file |
| L9-L10: UTC days, second resolution | EventLogRecord.swift:38-43 | 63 % of records share their second with another |
| L11: closed enums | EventLogRecord.swift:10-21 | An older `koko` skips lines from a newer build silently |
| L12: mixed store | Engine.swift:208 default `EventLog(.events)`; predicates without a process filter | 216,987 of 243,476 subsystem lines in 72 h came from `swiftpm-testing-helper` |

Source: [work/persistence.md](work/persistence.md), measured on this Mac on 2026-12-02. I re-read the cited code and confirmed that the `.iso8601` decoder accepts fractional seconds by running a three-line Swift check.

## 3. Coverage map

Gap counts are raw, before dedupe (from each slice). Section 5 has the deduped lists.

| Area | Directories | Log calls today | Reaches day file? | Raw P1/P2/P3 | Verdict |
|---|---|---|---|---|---|
| Event log pipeline | KokoPlatform/EventLogFile, KokoCore/EventLog | the sink + 1 error | it is the sink | 7 pipeline items | Works, but loses records at quit, on write failure and over the cap. Tests pollute the store |
| Engine (core loop, observing, state, mirror, requests, settings) | KokoPlatform/Engine minus the dispatcher | 12 | only the per-event line | 35/32/16 | A count per event. Launch, trust, quit, state.json and the mirror are unified-only or silent |
| Effect dispatcher | Engine/EffectDispatcher.swift, EventLogLine.swift | 7 | dropped-park and movePointer lines only | 11/8/4 | Failures are never in the file. Coalescing and drops are silent |
| Accessibility | KokoPlatform/Accessibility | 0 | no | 14/7/4 (13 after the drop) | Blind: step, error and observer failures are invisible |
| Window list, observing triggers, displays | KokoPlatform/WindowSystem, Observing, Displays | 0 | no | 12/9/7 | Blind |
| Command socket and CLI | KokoPlatform/CommandSocket, KokoCLI | 15 | `handled`/`dropped`/mismatch yes; lifecycle no; CLI nothing | 7/6/5 | Best covered, but a refusal is only `refused`, and the CLI and reply-loss paths are silent |
| Hotkeys, mouse tap, pointer | KokoPlatform/Hotkeys, MouseTap, Pointer | 5 | `hotkey <kind>` only | 11/6/4 | Registration and tap failures are unified-only |
| Overlay, HUD, debug, bar snapshot | KokoPlatform/ZoneOverlay, HUD, Debug, BarSnapshot | 1 | `announce on <screen>` only | 6/15/7 | Almost silent |
| Settings, trust, launch, login item, setup, boot session | KokoPlatform/Settings, Trust, Launch, LoginItem, Setup, BootSession | 10 | no | 8/10/5 | Failures only, codes are enum indexes, unified-only |
| App shell | KokoSpaces (AppDelegate, menu, Settings pages, build panel, name prompt, alerts) | 5 | `url <kind>` only | 22/29/14 | Settings-window and menu actions are written nowhere |
| Core: workspace rules | KokoCore/Workspace | 0 (pure) | through the Engine line only | 104/56/26 | Every refusal and choice is invisible |
| Core: commands | KokoCore/Command | 0 (pure) | `handled` line code only | 13/16/10 | About 45 refusals collapse to `refused` |
| Core: displays, zones, drag | KokoCore/Displays, Zones, Drag | 0 (pure) | pointer lines are `.debug` | 14/6/5 | A drop's outcome is never written |
| Core: settings, runtime state, hotkeys, eligibility, parking | KokoCore/Settings, RuntimeState, Hotkeys, Eligibility, Parking, Trust, Setup | 0 (pure) | through bare platform loaders | 14/10/3 | Decode fallbacks drop data silently |
| Core: events, read model, debug, bar snapshot | KokoCore/Events, ReadModel, Debug, BarSnapshot | 0 (pure) | n/a | 11/8/5 | `koko log` and `koko state` hide failures |
| Core: view models | KokoCore/BuildMode, NamePrompt, DeleteConfirmation, SettingsWindow, StatusMenu | 0 (pure) | n/a | 11/9/4 | A nil model drops the action without a trace |
| Consumers | e2e/, docs/, skills/, scripts/ | n/a | n/a | 6/7/2 + 7 doc mismatches | The oracle constrains line shapes (section 6.3) |

## 4. Problems with existing logs

### 4.1 Levels and wording

- `EventLogLine.level` (EventLogLine.swift:55-73) makes these kinds `.debug` unless `shown` changed: `activated`, `parkLanded`, `pointer`, and `observed` without a display change. Effectful activations and drops are therefore never persisted. Correction to two slice notes: `launched` is in practice notice, because `shown` goes from `[]` to the desk (consumers M1; all 11 launched lines in the reboot run are notice).
- The re-park cap (EffectDispatcher.swift:77-80) and "shown in the state but seen at its park point" (Engine.swift:216-220) repeat on every observation, and as bare notices.
- `movePointer` is logged as carried out although `warpPointer` returns Void and ignores the CGError (EffectDispatcher.swift:232; LiveWindowSystem.swift:113-116).
- Engine+Trust.swift:20 calls the first trusted reading a "grant". AppDelegate.swift:38 says "untrusted" when the engine is nil.
- The quit timeout line says nothing about which restores were unfinished (Engine+Termination.swift:19).
- Socket failures are all `.default`. `protocol_mismatch` and `not_trusted` fail every command but look like user errors (core-command-wire-10).
- TCCAccessibilityEntryResetter.swift:19 logs "reset the Accessibility entry" before `tccutil` has run and never reads its exit status.
- HotkeyService.swift:133-134 claims "which the registry logs", but the `Hotkey(binding.keys) == nil` path logs nothing.
- `LaunchAtLogin.swift:54` and `SingleInstance.swift:15` lack the error code and the pid.

### 4.2 Privacy (SW-28)

| Site | Leak |
|---|---|
| Engine+Termination.swift:33-34 | Combination (slot names) and profile name logged `.public`. The store shows "quit saved the arrangement of Alienware,built-in in profile home" |
| EffectDispatcher.swift:287-289 (`failureSummary`, :333-343) | Bundle id `.public`. The parking spec allows it on purpose; SW-28 lists bundle ids as private. This is decision D5 |
| EffectDispatcher.swift:233 | The pointer point is `.public` (debug) |
| LiveCommandSocketServer.swift:65, 147 | Socket path, which contains the account name, `.public` |
| LiveCommandSocketServer.swift:71, 320 | `\(error)` `.public` |
| EventLogFile.swift:109 | Error text with the home path `.public` |
| LiveSettingsFile.swift:63, 68 | `DecodingError` text `.public`. It can hold a typed modifier name |
| LiveHUD.swift:52 | `announce on <screen localizedName>`: a macOS display name, public. The e2e oracle parses it, so leave it and record the choice in SW-28 |

### 4.3 Persistence and pipeline bugs

Persistence:
- 19 categories never reach a file (L1). The socket lifecycle uses category `socket` through a bare Logger, so it skips the file even though `socket` is persisted (LiveCommandSocketServer.swift:21, 105, 126).
- There is no flush at quit (L4), no cap inside a day, and the newest file is not protected (L8).
- A failed write leaves no gap marker (L7). The closed enums hide lines from a newer build (L11).
- One unreadable day file fails the whole `koko log` (EventLogFile.swift:70-75; KokoCommand.swift:212-214).
- Retention keeps 31 files, one more than the 30 days intended (nit).

Error codes and handling:
- `(error as NSError).code` of a Swift enum error is its case index. This affects `SettingsError`, `RuntimeStateError` and `SettingsWritePreparationFailure` (LiveSettingsFile.swift:173; Engine+RuntimeState.swift:141; Engine+VariantRecovery.swift:38). `AccessibilityError` was fixed in b78e571e with `CustomNSError`.
- LiveCommandSocketServer.swift:82-84 overwrites errno before reading it (from the slice note; not re-checked).

Line order and test pollution:
- The `handled ... ok` socket line is written before the reply is encoded and sent (LiveCommandSocketServer.swift:296-317).
- The HUD line is written after the `NSHostingView` sizing that has crashed koko before (LiveHUD.swift:40-53).
- The per-event line is built after `state.handle` (L6).
- Tests use the default `EventLog(.events)` under the real subsystem (Engine.swift:208). This produced 89 % of the subsystem's lines, and e2e c3/c5/c7/c8 failed on foreign lines (consumers G8).

### 4.4 Doc mismatches (from [work/consumers.md](work/consumers.md))

- M1: persistence-and-recovery.md:238 says `launched` is debug; it is notice in practice.
- M2: two different lines are both called `launched`.
- M3: three docs give three different `log stream` incantations.
- M4: the "keys unverified" comment at events.ts:78 and fixtures/events.ts:105 is stale.
- M5: second resolution is not documented.
- M6: the shared category is not documented.
- M7: schema version text (not logging).

## 5. Gaps

### 5.1 Spot-check record

Raw gaps across the work files: about 299 P1, 234 P2 and 121 P3.

What I opened:
- 209 cited P1 sites, out of 299.
- 20 P2 sites.
- The cross-cutting claims:
  - the level rule;
  - `AccessibilityError`;
  - the oracle regexes;
  - the `EventLog` and `EventLogFile` code;
  - the `finish()` wiring;
  - the `invariantViolations` callers (tests only);
  - `.iso8601` decoding of fractional seconds, by running a Swift snippet.
- Total checked: 229.

Not opened in the spot-check (they rest on the slice note alone):
- the P1 rows marked "(not opened)" below;
- most `CommandResolver` refusal sites;
- `VariantDefinitions` adoption internals;
- `NamePromptView`;
- `LiveInstanceDetector`;
- the core P1s whose line ranges I only grepped for their guards.

Dropped (1):
- platform-accessibility-02 ("add `CustomNSError` to `AccessibilityError`"). It already exists (AccessibilityError.swift:15-23, commit b78e571e).

Corrected (8):

| Claim | Correction |
|---|---|
| platform-engine-core-01, core-events-readmodel-06 ("`launched` is debug, promote it") | It is notice whenever `shown` changes, which is every launch |
| platform-effect-dispatcher-01 ("the NSError code is the enum ordinal") | False for `AccessibilityError` since b78e571e. It still holds for `SettingsError`, `RuntimeStateError`, `SettingsWritePreparationFailure` and `CancellationError` |
| platform-engine-requests-settings-01 ("save failure is silent") | Logged, but as a code only and unified-only (`reportMirrorProblem`) |
| platform-command-socket-cli-01 ("start failure silent") | Logged by a bare Logger, and the caller drops the result |
| platform-command-socket-cli-02 ("accept thread dies silent") | Same as above |
| platform-hotkeys-mouse-pointer-02 ("tap creation silent") | A fixed-text error is logged, unified-only |
| consumers G7 ("the decoder rejects fractional seconds") | The `.iso8601` decoder accepts them, checked on this Mac |

Dedupe rules:
- One silent decision seen from the core and from its caller is one gap.
- A family of refusals inside one function is one gap.
- Duplicates the slice notes flagged themselves are merged:
  - platform-engine-observing-state-13 into -core-03;
  - core-events-readmodel-10 into core-handle-switch-06;
  - app-lifecycle-menu-setup-17 and -18.

### 5.2 Conventions for the proposed lines

Category, level and privacy:
- A line is category `events` and level `.notice` unless the row says otherwise.
- The public part holds window keys, workspace ids and numbers, member ids, display keys, zone ids, indexes, counts and closed reason codes.
- These go in the private part (`priv:`): names a person typed, titles, bundle ids, frames and points, profile and slot names, combinations, HUD text and paths.

Line shape:
- `<n>` is the Engine's event index.
- No new line starts with `#<digits> `, `hotkey `, `url `, `announce on` or `dropped park of window`, and none is appended to a `processed` line (section 6.3).

File column:

| Value | Meaning |
|---|---|
| Y | Reaches the day file as soon as it is written through `EventLog` |
| R | Needs the routing Issue (a bare Logger category today) |
| D | Debug tier only (decision D2) |
| CLI | Needs the CLI to append (decision D9) |

### 5.3 Legend (work files)

[per]: work/persistence.md
[con]: work/consumers.md
[pec]: work/platform-engine-core.md
[peos]: work/platform-engine-observing-state.md
[pers]: work/platform-engine-requests-settings.md
[ped]: work/platform-effect-dispatcher.md
[pax]: work/platform-accessibility.md
[pwod]: work/platform-windows-observing-displays.md
[pcsc]: work/platform-command-socket-cli.md
[phmp]: work/platform-hotkeys-mouse-pointer.md
[pohmd]: work/platform-overlay-hud-menu-debug.md
[pftl]: work/platform-files-trust-launch.md
[alms]: work/app-lifecycle-menu-setup.md
[asd]: work/app-settings-displays.md
[awbp]: work/app-workspaces-buildmode-prompt.md
[co]: work/core-observed.md
[chs]: work/core-handle-switch.md
[cfar]: work/core-fill-activated-relaunch.md
[cvssz]: work/core-variants-seats-send-zone.md
[cwdi]: work/core-waiting-displays-invariants.md
[cam]: work/core-arrangements-membership-misc.md
[ccr]: work/core-command-resolver.md
[ccw]: work/core-command-wire.md
[cdzd]: work/core-displays-zones-drag.md
[csrh]: work/core-settings-runtime-hotkeys.md
[cer]: work/core-events-readmodel.md
[cvm]: work/core-viewmodels.md

| Abbreviation | Work file |
|---|---|
| per | [persistence.md](work/persistence.md) |
| con | [consumers.md](work/consumers.md) |
| pec / peos / pers | [platform-engine-core](work/platform-engine-core.md) / [-observing-state](work/platform-engine-observing-state.md) / [-requests-settings](work/platform-engine-requests-settings.md) |
| ped / pax / pwod | [platform-effect-dispatcher](work/platform-effect-dispatcher.md) / [platform-accessibility](work/platform-accessibility.md) / [platform-windows-observing-displays](work/platform-windows-observing-displays.md) |
| pcsc / phmp / pohmd / pftl | [platform-command-socket-cli](work/platform-command-socket-cli.md) / [platform-hotkeys-mouse-pointer](work/platform-hotkeys-mouse-pointer.md) / [platform-overlay-hud-menu-debug](work/platform-overlay-hud-menu-debug.md) / [platform-files-trust-launch](work/platform-files-trust-launch.md) |
| alms / asd / awbp | [app-lifecycle-menu-setup](work/app-lifecycle-menu-setup.md) / [app-settings-displays](work/app-settings-displays.md) / [app-workspaces-buildmode-prompt](work/app-workspaces-buildmode-prompt.md) |
| co / chs / cfar / cvssz / cwdi / cam | [core-observed](work/core-observed.md) / [core-handle-switch](work/core-handle-switch.md) / [core-fill-activated-relaunch](work/core-fill-activated-relaunch.md) / [core-variants-seats-send-zone](work/core-variants-seats-send-zone.md) / [core-waiting-displays-invariants](work/core-waiting-displays-invariants.md) / [core-arrangements-membership-misc](work/core-arrangements-membership-misc.md) |
| ccr / ccw / cdzd / csrh / cer / cvm | [core-command-resolver](work/core-command-resolver.md) / [core-command-wire](work/core-command-wire.md) / [core-displays-zones-drag](work/core-displays-zones-drag.md) / [core-settings-runtime-hotkeys](work/core-settings-runtime-hotkeys.md) / [core-events-readmodel](work/core-events-readmodel.md) / [core-viewmodels](work/core-viewmodels.md) |

### 5.4 P1 (164)

#### A. Pipeline

| ID | Where | Silent today | Proposed line / fix | File | Volume | Source |
|---|---|---|---|---|---|---|
| P1-01 | EventLogFile.swift:63-66; KokoSpacesApp.swift:33; AppDelegate.swift:18-24 → Engine+Termination.swift:16-26 | Nothing awaits the day-file writer at quit; queued records die with the process | Await `eventLogFile.finish()` (bounded, 1 s) after `engine.quit()`; `quit flushed <k> records in <ms> ms` | Y | 1/run | [per] L4 |
| P1-02 | EventLogFile.swift:96-110 | A failed append is unified-only (`event-log`); no count, no gap; the error text with the home path is public | `log gap: <k> records not written (<code>) since <time>` on the next good append; path private · `.error` | Y | rare | [per] L7 |
| P1-03 | EventLogFile.swift:102, 106, 117-132 | Prune only when a new UTC day starts; no cap inside a day; the size loop may delete today's file | In-day cap with one `log capped: day file at <MB>, dropping until next day` · `.error`; never delete today's file | Y | rare | [per] L8 |
| P1-04 | 19 bare `Logger` categories, about 45 calls (EffectDispatcher.swift:287; Engine+Trust.swift:20, 28; Engine+Termination.swift:19; LiveCommandSocketServer.swift:105, 126, 317, 320; LiveSettingsFile.swift:63-173; …) | None reaches the day file. Socket lifecycle uses `socket` through a bare Logger | Route every call through `EventLog` (process-wide sink or injection, D8), keeping the text | R | 50-200/day | [per] L1; [con] G6; [pcsc] 09 |
| P1-05 | EventLogRecord.swift:38-43; KokoSpacesApp.swift:111 | No run identity, second resolution (63 % share a second) | `launch pid <p> version <v> build <b> commit <c> bundled <y/n> macOS <v> boot <id8> settings <ok/new/set-aside> state <ok/missing/set-aside>`; `seq` per record; ms time (decoder already accepts it) | Y | 1/run | [per]; [alms] 08; [cvm] 01; [con] G7; [cer] 22 |
| P1-06 | EventLogRecord.swift:10-21, 47-51; KokoCommand.swift:212-216; EventLogFile.swift:70-75 | `koko log` skips unknown category/level silently, drops a record whose `--json` encode fails, and fails entirely on one unreadable file | Open enums (`unknown(String)`); stderr `koko: skipped <n> unreadable lines`; per-file read warnings | n/a | - | [per] L11; [cer] 09 |
| P1-07 | Engine.swift:208; e2e/src/oracles/events.ts:119; docs predicates | Tests log under the real subsystem (216,987 of 243,476 lines); e2e c3/c5/c7/c8 failed on foreign lines | Test subsystem `dev.diegorv.koko-spaces.tests`; `process == "KokoSpaces"` in every predicate | n/a | - | [per] L12; [con] G8 |

#### B. The Engine's per-event line

| ID | Where | Silent today | Proposed line / fix | File | Volume | Source |
|---|---|---|---|---|---|---|
| P1-08 | Engine.swift:427-433 | Only `effects <k>`: which windows were parked, restored, focused is never written | Separate line `effects of <n>: park 41,42 restore 12 focus 12 announce movePointer` at the processed line's level | Y | per event with effects | [pec] 02; [ped] 10; [con] G1; [cer] 02; [cfar] 30; [ccr] 10 |
| P1-09 | EventLogLine.swift:55-73 | `activated`, `parkLanded`, `pointer`, quiet `observed` are `.debug` unless `shown` changed, so effectful ones never persist (corrected: `launched` is notice in practice) | Notice when effects > 0 or windows/workspaces changed; keep no-op pointer moves `.debug` | Y | +hundreds/day | [pec] 01; [ped] 09; [con] G5 |
| P1-10 | WorkspaceState+Activated.swift:34-70, 137-162 | `activated` names no pid or window and not the branch taken | `activation <n> pid <p> window <k/none> -> <focused/sibling <k>/refused: left-alone previous/brought into build/switched ws <id> display <d>/cleared: untracked/no owner/owner shown>` | Y | ~400/day | [con] G2; [cer] 11; [cfar] 17, 18, 19, 20, 21, 24 |
| P1-11 | Engine.swift:418-419, 570-578 | An activation read before koko's park landed becomes `[]` | `activation <n> ignored: read before park of window <k>` | Y | rare | [pec] 03; [peos] 13 |
| P1-12 | Engine.swift:409; WorkspaceState+Handle.swift:80-94 | Landed parks are fed with `_ = state.handle(landed)`: no index, no line; three silent exits | `park landed window <k> <accepted/not a park point/untracked/no main display>`; accepted `.debug`; point priv | Y/D | per park | [pec] 04; [chs] 06; [cer] 10 |
| P1-13 | Engine.swift:416-420; EffectDispatcher.swift:166-172 | A drag's free placement discards the window's pending move | `drop <n> window <k> pending move discarded` | Y | per drop | [pec] 06; [ped] 06 |
| P1-14 | Engine.swift:260-268, 307-313 | `send` after `finish()` ignores `enqueue` returning false | `event dropped after shutdown: <kind>` · `.error` | Y | rare | [pec] 14 |
| P1-15 | Engine.swift:345-356, 404-514 | No time per event | `slow <n> <kind> took <ms> ms` over 50 ms; all durations in the debug tier | Y/D | rare | [pec] 15 |
| P1-16 | WorkspaceState+Handle.swift:27-31 | Events before launch return `[]` and read as `effects 0` | `event <n> dropped: not launched` (user commands only) | Y | rare | [chs] 02 |
| P1-17 | WorkspaceState+Switch.swift:53, 63, 115; Handle.swift:98-126, 228-229; Send.swift:6-19; Activated.swift:77-89 | Switch, focus, new-workspace and switch-by-number refusals read as `effects 0` | `refused <n> <kind>: <no target display/not shown/no workspace <num>/...>` through decision notes (section 6) | Y | per refused press | [chs] 07; [cer] 04; [cvssz] 22; [cfar] 25 |

#### C. Launch, relaunch, quit, trust, state and mirror

| ID | Where | Silent today | Proposed line / fix | File | Volume | Source |
|---|---|---|---|---|---|---|
| P1-18 | Engine+Launch.swift:27-28 | `guard !mirrors.blocked else { return }`: koko never launches, no line | `launch stopped: variant mirror blocked` · `.fault` | Y | rare | [pec] 09; [peos] 07 |
| P1-19 | Engine+Launch.swift:16, 29-36, 55-66 | The launch waits silently (untrusted, window list unreadable and retried) | `launch waiting: <untrusted/window list unreadable> attempt <i>` (first and every 10th) | Y | rare | [pec] 10 |
| P1-20 | WorkspaceState+Handle.swift:55-60; Engine+Launch.swift:37-48 | Resume vs fresh vs damaged-as-fresh decided silently; `launched` has no payload | `launch <n> <resumed/fresh: no state/fresh: damaged (no main/nothing shown)> workspaces <w> windows <k> places <p> variants <v>` | Y | 1/run | [pec] 11; [cer] 06; [chs] 03; [cfar] 04 |
| P1-21 | WorkspaceState+Relaunch.swift:96-110; WaitingPlaces.swift:188-219 | Each persisted window is re-matched, turned into a waiting place, or forgotten, unlogged | `relaunch window <k> pid <p> -> <rematched/waiting place/forgotten: <reason>>` + counts | Y | 1 burst/run | [cfar] 01; [cwdi] 04 |
| P1-22 | Relaunch.swift:67, 75-76; BootSessionReader.swift:14-27 | `isSameBoot` trusts every pid or none; an unreadable boot id is 0 and equals another 0 | `relaunch boot <same/other> state <id8> now <id8>`; `.error` when either is 0 | Y | 1/run | [cfar] 02; [pftl] 15 |
| P1-23 | Relaunch.swift:71-94, 114-120, 172-193; Handle.swift:306-320 | Relaunch repairs (show all/build → normal, displays given workspaces), a locked or display-less launch observation, visibilities overwritten from CoreGraphics; first-launch windows never tracked | `relaunch repaired <view normal from showAll/...>`, `launch observation ignored: <locked/no displays>`, `relaunch visibility window <k> <shown→parked/...>` (per-window `.debug`) | Y/D | 1/run | [cfar] 03, 05, 06, 07; [chs] 04 |
| P1-24 | Relaunch.swift:210-238 | The relaunch rescue pass returns `[]` with no main display and skips windows silently | `relaunch rescue skipped window <k>: <reason>` | Y | 1/run | [cfar] 22 |
| P1-25 | Engine+Termination.swift:16-35; AppDelegate.swift:18-24; Relaunch.swift:271-276 | Quit: vague timeout, unfinished restores unnamed, quit rule skipped when not launched, nil engine → `terminateNow`, all unified or silent; arrangement line leaks names | `quit <n> restores <r> unfinished [<k>...] in <ms> ms`; `quit skipped: <not launched/no engine>`; arrangement line with profile index, names priv | Y | 1/run | [pec] 12, 18, 23; [alms] 07, 10; [cfar] 23; [ped] 16; [con] G13 |
| P1-26 | Engine+Trust.swift:14-32; LiveTrustSource.swift:58-93 | First untrusted reading silent; first trusted called a "grant"; grant/revoke unified-only; poll start/stop silent | `trust <untrusted/trusted/revoked> (<first reading/change>) polling <on/off>` | R | rare | [pec] 13; [pftl] 06, 07, 18 |
| P1-27 | TCCAccessibilityEntryResetter.swift:15-21 | "reset" logged before `tccutil` runs; exit status never read | `tcc reset started`, then `tcc reset exit <status>` | R | rare | [pftl] 05; [alms] 17 |
| P1-28 | SingleInstance.swift:14-17; LiveInstanceDetector.swift:15-25 (not opened); KokoSpacesApp.swift:93-97 | No pid of either copy; a show request while trusted does nothing silently | `second instance pid <p>; running pid <q> asked to show`; `show request ignored: trusted` | R | rare | [pftl] 08; [alms] 11 |
| P1-29 | Engine+RuntimeState.swift:16-29, 138-144; RuntimeStateCodec.swift:33-39; WorkspaceState.swift:221-248; LiveRuntimeStateFile.swift:20-37 | Missing and good state.json are silent; a refused/broken one logs `<Type> <case index>`, key path priv; dropped waiting places (`LenientPlace try?`) silent; one bad key loses the desk | `state.json loaded schema <v> workspaces <w> windows <k> places <p> dropped places <d>` / `state.json missing` / `state.json set aside: <keyNotFound/typeMismatch/refused schema <n> (build <m>)> at <keys>` · `.fault` | R | 1/run | [peos] 02, 03; [csrh] 07; [cdzd] 14; [chs] 16, 24; [pftl] 12; [co] 24 |
| P1-30 | Engine+RuntimeState.swift:83; Engine+Settings.swift:281 | State and settings writes skipped while the mirror is blocked or unsettled | `state.json write skipped: mirror <blocked/unsettled>` (per transition) | Y | rare | [peos] 01; [pers] 02 |
| P1-31 | Engine+RuntimeState.swift:110-127; LiveBarSnapshotFile.swift:18-21 | Bar snapshot skipped when the state write failed; failure in bare `bar-snapshot` | `bar snapshot skipped: state write failed`; failure through EventLog | R | rare | [peos] 04; [pohmd] 06 |
| P1-32 | Engine+VariantRecovery.swift:44-80; VariantMirror.swift:26-42; RuntimeStateCodec.swift:59-61 | Reconcile outcome and an unreadable mirror intent (`try?` → nil) unlogged | `variant reconcile intent <present/absent/unreadable> receipt <match/no> applied [..] ambiguous [..] ignoredRemoval [..] archive <y/n>` | R | 1/run | [peos] 06; [csrh] 08, 09 |
| P1-33 | Engine+VariantRecovery.swift:92-112 | `settleUncertainMirror` outcomes, incl. the HUD-only "changed during recovery" | `variant mirror settle <confirmed desired/confirmed previous/conflict/unreadable>` | R | rare | [peos] 05 |

#### D. Settings

| ID | Where | Silent today | Proposed line / fix | File | Volume | Source |
|---|---|---|---|---|---|---|
| P1-34 | LiveSettingsFile.swift:96-104 | `save` decodes with `try?`: an undecodable file is overwritten with no `.bad`; a decodable one is rewritten without dropped entries | `settings save: on-disk file unreadable (<reason>), replaced` / `settings save: <n> entries koko could not read were dropped` · `.error` | R | per save | [pftl] 01, 02; [csrh] 10 |
| P1-35 | LiveSettingsFile.swift:146; LiveRuntimeStateFile.swift:35 | Setting a file aside deletes the earlier `.bad` | `<file>.bad replaced (previous copy deleted)` | R | rare | [pftl] 03 |
| P1-36 | SettingsCodec.swift:43-58; LiveSettingsFile.swift:47-82, 142-173 | A fatal decode logs `<Type> <case index>`; key path priv; `:63/:68` echo error text public | `settings unreadable, set aside: <keyNotFound schemaVersion/typeMismatch at barTopInset/unsupported schema 7 (reads 1)>` (keys only) · `.error` | R | rare | [csrh] 06; [pftl] 04 |
| P1-37 | UserSettings+Codable.swift:21-30, 42, 53-78; FocusBorderSettings.swift:49-67; BarTopInset.swift:10-13; AccordionPadding.swift:8-10 | A wrong-typed or out-of-range key silently becomes the default (bad colour → no border) | Decode-notes collector: `settings key <name> rejected (<wrongType/outOfRange/notFinite/badColour>), using <default>` | R | ≤1/run | [csrh] 01; [cdzd] 12 |
| P1-38 | UserSettings+Codable.swift:43-50, 81-111; DisplayProfile.swift:26-36; SlotRule.swift:24-30 | Profiles all-or-nothing: one bad rule drops every profile and the active one; preferences dropped or collapsed in random order | `settings profiles unreadable at <keys>: <n> dropped`; `profile <i> preference key <k> dropped`; `active profile not among <n>` | R | rare | [csrh] 02; [cdzd] 10; [cvm] 11; [ccr] 17 |
| P1-39 | AppRule.swift:88-105 | Rule entries dropped (undecodable, out of range, empty, duplicate), then saved away | `settings appRules[<i>] dropped (<reason>)`; `kept <k> of <n>`; bundle id priv | R | rare | [csrh] 03 |
| P1-40 | VariantSeat.swift:35-51; VariantDefinition.swift:31-38; TemplateAccordion.swift:33-50; Template.swift:25-31; HotkeySettings+Codable.swift:12-39 | Seats, accordion marks and template zones dropped; one bad hotkey resets all 13 | `settings variants[<n>][<i>].seats[<j>] dropped (<reason>)`; `hotkeys unreadable at <path>: all 13 reset` | R | rare | [csrh] 04, 19; [cdzd] 11 |
| P1-41 | Engine+Settings.swift:307-316; Engine+VariantRecovery.swift:37-40 | Corrected: a failed write is logged, but `(error <code>)` only, no type or domain, unified-only | One failure helper: `<action> failed: <Type> <domain> <code> errno <e> stage <s>` | R | rare | [pers] 01; [pftl] 11 |
| P1-42 | Engine+Settings.swift:287, 292-300 | `variants` subtracted from a save or re-added from the durable mirror, silently | `settings save fields [..] variants <from mirror/written/withheld: <reason>>` | Y | per save | [pers] 03 |
| P1-43 | VariantSeat.swift:22-28; WorkspaceState+VariantDefinitions.swift:63-151 (not opened in full) | Adoption drops seats past the zone count, unnumbered workspaces, blank or duplicate variant names | `variants adopted ws <num>: variants <v> dropped seats <s> dropped names <d>` | Y | rare | [csrh] 05; [cvssz] 06, 07, 08 |
| P1-44 | Engine+Templates.swift:29, 31, 105-112; UserSettings+Templates.swift:9-55; TemplateOverwriteConfirmation.swift:17-19 | Template save/rename/overwrite return Bool, discarded (`_ =`) or `guard … return` | `template <save/rename/overwrite> <done zones <z>/refused <blank/taken/noZones/notFound/builtIn>>` | Y | rare | [pers] 05, 06; [csrh] 14; [alms] 03 |
| P1-45 | Engine+Settings.swift:14, 24, 33, 43, 56; WorkspaceState+Accordion.swift:164-168; SettingsWindowView.swift:125, 270, 283 | Invalid border width, bar inset, padding, hotkeys and rule numbers are refused with a bare `return` | `setting <name> refused: <reason>` | Y | rare | [asd] 05; [cam] 15; [pers] 10 |
| P1-46 | SettingsWindowView.swift:262, 323-329 | A colour that does not convert to sRGB is dropped | `setting focusBorderColor refused: not sRGB` | Y | rare | [asd] 06 |
| P1-47 | LaunchAtLogin.swift:46-68; LiveLoginItemService.swift:12-21; SettingsWindowView.swift:108, 114 | Only failures logged (no code); `notFound`/unknown fold into `notRegistered`; status changes unlogged | `login item <register/unregister> requested -> <raw status>`; `login item status <a> -> <b>` on change | R | rare | [asd] 09; [pftl] 13, 14; [cvm] 10 |

#### E. Commands, socket and CLI

| ID | Where | Silent today | Proposed line / fix | File | Volume | Source |
|---|---|---|---|---|---|---|
| P1-48 | CommandResolver.swift (about 45 `refused(` sites, e.g. :103, 213-216, 236-241, 485, 512, 1096, 1105); ProfileChange.swift:52-119; CommandLogLine `outcome` | Every refusal is public `refused`/`usage`; the reason is in the private message; "no front window" hides five causes | Closed `RefusalReason` slug on `Failure`, off the wire: `-> refused reason <slug> rev N` | Y | per refusal | [ccr] 01, 03, 12, 20; [ccw] 04; [cam] 31 |
| P1-49 | CommandResolver.swift:149, 183, 221, 288, 440, 515, 930, 945, 1074 | A no-op success is `ok rev N` with no reason and no Engine line | `ok noop <slug> rev N` | Y | rare | [ccr] 04; [ccw] 07 |
| P1-50 | Engine+Command.swift:36-37; Engine+Settings.swift:118-192; Engine+Menu.swift:17-35; WorkspacesPageView.swift:345-361; DisplaysPageView.swift:393-412; SettingsWindowModel.swift:183-195, 567-584 | Settings-window and status-menu commands skip the socket: refusals and outcomes written nowhere | `settings command <kind> from <control/menu> -> <ok/refused <slug>>` in `commandReply` and the profile/arrangement entry points | Y | per click | [pers] 04; [ccr] 02; [awbp] 01, 02; [asd] 01, 02; [cvm] 07, 08; [peos] 25; [alms] 04 |
| P1-51 | ProfileChange.swift:57-64, 93-125; WorkspaceState+Handle.swift:150-181; SavedArrangement.swift:43-69 | Removing a profile deletes its saved arrangements and may clear the active one; a slot rename re-keys and can overwrite an arrangement | `profiles <n> -> <m> active <set/cleared> arrangements <a> -> <b> rekeyed <r> overwritten <o>`; `.error` when overwritten > 0; names priv | Y | rare | [ccr] 07; [cer] 07; [chs] 14; [cdzd] 13 |
| P1-52 | CommandResolver.swift:972-985; WorkspaceState+SavedArrangements.swift:31-63; AppRules.swift:30-48 | An arrangement save rewrites app rules from the desk; refusals, skipped apps and counts are private | `arrangement saved ws <w> placements <p> replaced <y/n>; app rules <a> -> <b> added <x> changed <y> skipped ambiguous <m> unnumbered <u>` | Y | rare | [ccr] 08; [cam] 06, 26, 27 |
| P1-53 | Engine.swift:466-476; Engine+Settings.swift:222-236; AppRule.swift:60-79; CommandResolver.swift:435-441, 487-502 | Reorder, renumber and delete rewrite or drop app rules and preferred displays; the swap partner is unnamed | `renumber ws <id> <old>-><new> partner <id> <new>-><old>; app rules <a>-><b> dropped <d>; preferences changed <p>` | Y | rare | [pec] 08, 22; [ccr] 05, 06; [csrh] 12; [pers] 13; [cam] 24 |
| P1-54 | CommandRequest.swift:104-127 | Header and body failures collapse to `.invalid` → `? dropped not request JSON`, false for valid JSON from an older CLI | `? dropped not request JSON: <not json/no protocol/unknown command/missing <key>/wrong type <key>> bytes <n>` | Y | rare | [ccw] 01 |
| P1-55 | LiveCommandSocketServer.swift:286-322; CommandProtocol.swift:11-15 | `handled … ok` is written before encode/send; an encode or write failure is bare and has no command | `? reply not sent <command> <encode/write>: <coding path/errno>` · `.error`, or log the handled line after send | Y | rare | [pcsc] 03, 04; [ccw] 02 |
| P1-56 | LiveCommandSocketClient.swift:15-56; CommandTransportResult.swift:4-10 | The CLI logs nothing; `notResponding` = 7 causes, `notRunning` = every connect errno; reply decode `try?` | `cli <command> -> <not_running errno <e>/not_responding at <socket/write/wait/read/decode: <path>>>` | CLI | per failed call | [pcsc] 05, 06; [ccw] 03, 08; [cer] 14 |
| P1-57 | CommandParser.swift:42-1000; KokoCLI.swift | Client-side usage and help outcomes go only to stderr | `cli <first word> exit <n> <ok/usage: <static prefix>/help> flags [..] operands <k>` (argv priv; ping/state ok at debug) | CLI | per call | [ccw] 05 |
| P1-58 | LiveCommandSocketServer.swift:62-107, 129-133; KokoSpacesApp.swift:106 | Corrected: start failures are logged, unified-only, path public; the caller drops the Bool | `socket not listening: <reason>` · `.fault`, path priv | R | rare | [pcsc] 01 |
| P1-59 | LiveCommandSocketServer.swift:187-208, 225-228 | Corrected: the accept thread's death is unified-only; the CLI sees "not running" for the rest of the run | `socket stopped accepting: <poll errno/listener failed>` · `.fault` | R | rare | [pcsc] 02 |
| P1-60 | SocketCalls.swift:24, 31; LiveCommandSocketServer.swift:89, 249-252 | `setsockopt`/`fcntl` results ignored | `socket option <name> failed errno <e>` · `.error` | R | rare | [pcsc] 07 |
| P1-61 | KokoCommand.swift:181 | `koko state` reads settings with `try?`: unreadable looks like "no preferences" | stderr warning + `cli state settings <missing/unreadable/undecodable>` | CLI | rare | [cer] 08 |
| P1-62 | AppDelegate.swift:29-44; SwitchURL.swift:11-32 | One "not a switch URL" text for six rejections; a malformed `display=` silently becomes nil; nil engine reported as untrusted | `dropped url: <bad scheme/no number/out of range/...>`, `url display ignored: malformed` (not `url …`, see 6.3); URL priv | R | rare | [alms] 05, 06; [cer] 01 |

#### F. Effects

| ID | Where | Silent today | Proposed line / fix | File | Volume | Source |
|---|---|---|---|---|---|---|
| P1-63 | EffectDispatcher.swift:274-289 | `effect not carried out` is bare (never in the file), bundle id public, no duration, a `CancellationError` looks like an AX failure (AX code correct since b78e571e) | Same text through EventLog `.error` + `after <ms> ms` + `cancelled` | R | ~44/10 h | [ped] 01; [con] G6 |
| P1-64 | EffectDispatcher.swift:99-102, 116-118 | Whole batches dropped while not running, the quit batch included | `effects of <n> dropped: dispatcher stopped (<k>)` | Y | rare | [ped] 02 |
| P1-65 | EffectDispatcher.swift:88-95 | `stop()` drops pending effects and cancels drains | `dispatcher stopped: dropped <k> pending on <l> lanes` | Y | rare | [ped] 03 |
| P1-66 | EffectDispatcher.swift:175-179, 205-215 | A newer effect replaces a window's pending move; keyboard effects drop older focus | Count per event at notice when > 0; each replacement `.debug` | Y/D | per switch | [ped] 04, 05 |
| P1-67 | EffectDispatcher.swift:76-80, 139-144 | Re-park cap: bare notice repeating every observation | Once per window per period via EventLog: `re-park capped window <k> (<n> in <s> s), left alone` | R | rare | [ped] 07 |
| P1-68 | EffectDispatcher.swift:252-258; LiveWindowSystem.swift:92-94 | A park whose position cannot be read back yields no landed event | `park of window <k>: landed position unread` | Y | rare | [ped] 08; [pwod] 05 |
| P1-69 | EffectDispatcher.swift:182-192 | Focus feedback consumed or confirmed silently | `activation pid <p> taken as koko's own focus` | D | per focus | [ped] 11 |
| P1-70 | Engine.swift:216-220, 509 | "shown in the state but seen at its park point": bare, repeats | Once per window until it changes, via EventLog | R | rare | [pec] 05 |
| P1-71 | LiveWindowSystem.swift:104-116; EffectDispatcher.swift:226-234 | The warp's CGError is ignored and `movePointer` logged as done; a nil pointer location counts as "not on the display" | `movePointer failed CGError <e>`; `movePointer: pointer location unknown` | Y | rare | [pwod] 07, 21; [ped] 14 |

#### G. Accessibility, window list and displays

| ID | Where | Silent today | Proposed line / fix | File | Volume | Source |
|---|---|---|---|---|---|---|
| P1-72 | AccessibilityElement.swift:72-84, 106-129 | A failed step throws a bare AXError: which step and attribute is lost; `activateApp` failure becomes `.failure` | `ax <restore/park/focus> window <k> step <setPosition/setSize/raise/activateApp> AXError <c>` · `.error` | R | per failure | [pax] 01, 03 |
| P1-73 | AccessibilityElement.swift:54-61 | A window missing from the app's AX list throws `invalidUIElement`, like a dead element | `ax window <wid> not listed by pid <p> (<n> windows)` | R | rare | [pax] 04 |
| P1-74 | AccessibilityWorker+Windows.swift:11-17; WindowScan.swift:35-51; AppAnswer+Reading.swift:10; WorkspaceState+Observed.swift:191 | An app that times out or errors becomes `notAnswering` and its windows freeze, unlogged; a cancelled scan reports `timedOut` | On transition: `app pid <p> not answering (<timeout/AXError <c>/cancelled>)` / `app pid <p> answering again` | R | per transition | [pax] 05; [pwod] 02; [co] 14; [cer] 05 |
| P1-75 | AccessibilityElement.swift:25-28, 142-145; AccessibilityWatcher.swift:66-67, 103-107, 126-129 | Windows with id 0, no layer or no frame are dropped by `compactMap` | `scan pid <p> dropped <n> windows: id0 <a> noLayer <b> noFrame <c>` when > 0 | R | per scan with drops | [pax] 06, 07; [cer] 16 |
| P1-76 | AccessibilityElement.swift:87-104, 149-175 | Non-timeout errors become nil, `apiDisabled` included | `ax read <attribute> pid <p> AXError <c>` once per (pid, code) | R | rare | [pax] 08 |
| P1-77 | AccessibilityElement.swift:131-138; LiveWindowSystem.swift:163-167 | Focused window: none, id 0 and an error look the same; `try?` | `focused window pid <p> unread: <none/id0/AXError <c>>` (error at notice) | D/R | per scan | [pax] 09; [pwod] 04 |
| P1-78 | AccessibilityPlan.swift:58-62 | A focus on a minimized window has no steps and "succeeds" | `focus of window <k> skipped: minimized` | Y | rare | [pax] 10 |
| P1-79 | AccessibilityWatcher.swift:41-52, 86-92; AccessibilityWorker.swift:46-53 | `AXObserverCreate` failure → no watcher; `AXObserverAddNotification` results ignored | `ax observer pid <p> <not created AXError <c>/notification <name> not added AXError <c>>` | R | rare | [pax] 11, 12; [con] G3 |
| P1-80 | AccessibilityWorker.swift:69-84 (not opened) | Calls cancelled when a worker ends are not marked | `ax call cancelled pid <p> <op>` | D | - | [pax] 13 |
| P1-81 | AccessibilityWorker+Windows.swift:22-58; AccessibilityPlan.swift:20-35 (not opened) | Which plan (steps) ran per effect is not recorded | `ax plan window <k> <steps>` | D | per effect | [pax] 14 |
| P1-82 | WindowListReader.swift:12-21; LiveWindowSystem.swift:30; Engine+Observing.swift:82-89, 150-156 | An unreadable window list drops the scan; the 2 s check skips a tick (nil, scan in flight) | `window list unreadable (<scan/check>)`, once per transition | R | rare | [pwod] 01; [peos] 08, 09, 10 |
| P1-83 | WindowListReader.swift:24-43; PointerService.swift:172-183 | Entries missing id/owner/layer/bounds skipped; the on-screen list falls back to `[]`, so a mouse-down sees no window | `window list skipped <n> entries`; `on-screen window list unreadable` | R | rare | [pwod] 03, 11; [phmp] 10 |
| P1-84 | LiveWindowSystem.swift:88-90, 176-182 | `CGGetActiveDisplayList` failure gives no display frames for a restore | `display list unreadable CGError <e>` | R | rare | [pwod] 06 |
| P1-85 | LiveDisplayProvider.swift:15-46, 60-64 | A screen with no UUID is left out; no screens gives `[]` | `display without UUID ignored (<n> screens)`; `no screens` | R | rare | [pwod] 08, 09 |
| P1-86 | LiveObservationTriggers.swift:62-68 | A reconfiguration triggers a scan with no record of which displays came or went | `displays <n> [<key> main/built-in ...] configuration <id>` on every change (names priv) | Y | rare | [pwod] 10 |
| P1-87 | LiveWindowSystem.swift:184-193; WaitingPlaces.swift:66-70 | sysctl failure → process start 0, which the core reads as "process gone" | `process start unread pid <p>` | R | rare | [pwod] 12; [co] 22; [cwdi] 22 |
| P1-88 | Engine+Observing.swift:29-42 | A foreground notice is dropped by one of seven guards | `foreground pid <p> ignored: <reason>` (`.debug`; notice when the window is not shown) | D/Y | per app switch | [peos] 11 |
| P1-89 | Engine+Observing.swift:76-80, 128-135 | Scans cancelled by a revocation or a newer request vanish | `scan cancelled: <revoked/superseded>` | D | per scan | [peos] 12 |

#### H. Hotkeys, mouse tap, pointer service

| ID | Where | Silent today | Proposed line / fix | File | Volume | Source |
|---|---|---|---|---|---|---|
| P1-90 | LiveMouseTap.swift:83-86 | The tap disabled by timeout or user input is re-enabled silently; drags in between are lost | `mouse tap disabled by <timeout/user input>; re-enabled` (rate-limited) | R | rare | [phmp] 01 |
| P1-91 | LiveMouseTap.swift:42-60; PointerService.swift:95-101 | Corrected: creation failure logs a fixed text, no reason, unified-only | `mouse tap not created (trusted <y/n>)` · `.fault` | R | rare | [phmp] 02 |
| P1-92 | HotkeyService.swift:98-141; CarbonHotkeyRegistry.swift:50-62 | `try?` register; refusals kept only for the UI; `registeredBindings` = the whole table even with refusals, so the same table never retries; Carbon logs a key code only | `hotkeys registered <n> refused <k> [<combo> <event> status <s>]` | R | per change | [phmp] 03, 04; [csrh] 18; [cvm] 20 |
| P1-93 | HotkeyService.swift:123-131 | Build-mode bindings that fail are dropped by `compactMap` | `build mode hotkeys registered <n> of <m>` | R | per build mode | [phmp] 05 |
| P1-94 | Engine+Settings.swift:259-267; HotkeyService.swift:82-111; HotkeyRecorder.swift:12-20; SettingsWindowView.swift:213-233 | Recording unregisters every hotkey; outcomes and a nil key monitor are unlogged; a recording left on keeps hotkeys off | `recording hotkey <started/accepted <combo>/refused <reason>/cancelled/ended>`; `key monitor not created` (not `hotkey …`, see 6.3) | Y | rare | [pers] 07; [phmp] 06; [asd] 07, 08, 10; [csrh] 17 |
| P1-95 | HotkeyService.swift:137-141 | A press with a nil engine is dropped with no line | `dropped hotkey press: no engine` | R | rare | [phmp] 07 |
| P1-96 | CarbonHotkeyRegistry.swift:68-101 | The Carbon handler returns `eventNotHandled` for an unreadable event or unknown id | `carbon hotkey event ignored: <status/unknown id <i>>` | R | rare | [phmp] 08 |
| P1-97 | HotkeyService.swift:59-61 | `start()` with no engine returns: no hotkeys at all | `hotkey service not started: no engine` · `.fault` | R | rare | [phmp] 09 |
| P1-98 | PointerService.swift:215-229 | The grab silently moves to the resized candidate window | `pointer grab moved to window <wid> (resized)` | D | per drag | [phmp] 11 |

#### I. Drag (core)

| ID | Where | Silent today | Proposed line / fix | File | Volume | Source |
|---|---|---|---|---|---|---|
| P1-99 | WorkspaceState+Pointer.swift:81-133 | A drop takes one of eight outcomes or a seven-condition refusal; the pointer line is `.debug` and says neither | `drop <n> window <k> <move/resize> shift <y/n> -> <snapped zone <z> display <d>/crossed free display <d>/stayed: <reason>/dividers moved/free placement/refused: <reason>>` (frames priv) | Y | tens/day | [cdzd] 01, 02; [cer] 15 |
| P1-100 | WorkspaceState+Pointer.swift:125-132 | With no arrangement for the configuration the free placement is not recorded, yet visibility and `acceptedFreePlacement` are set | `drop <n> window <k> free placement not recorded: ws <id> has no arrangement for <config>` · `.error` | Y | rare | [cdzd] 03 |
| P1-101 | WorkspaceState+Pointer.swift:113-117, 150-196; ZoneGeometry+Divider.swift:43-89 | Divider rule skipped (seven reasons) turns a zone member free; magnet, clamp or unchanged layout; neighbours left alone or parked not restored | `divider <n> <edge> zone <z> requested <f> applied <f> <snapped/clamped/unchanged>`; `divider skipped: <reason> -> free` | Y | per resize drop | [cdzd] 04, 05 |
| P1-102 | WorkspaceState+Pointer.swift:13-20, 213-223 | A mouse-down arms nothing (show all, untracked, left alone, parked, no owner, hidden) | `drag ignored: <reason> window <k/none>` on the gesture's first drag event | Y | per ignored drag | [cdzd] 06 |
| P1-103 | WorkspaceState+Pointer.swift:228-255 | Move vs resize classification (resize first, 2 pt) never recorded | `drag <n> <armed→moving/armed→resizing> window <k> dx dy dw dh` | Y | per drag | [cdzd] 07 |

#### J. Overlay, HUD, probes

| ID | Where | Silent today | Proposed line / fix | File | Volume | Source |
|---|---|---|---|---|---|---|
| P1-104 | ZoneOverlay.swift:66-73 | The overlay hides when it cannot place its panel | `zone overlay hidden: <no engine/no panel frame/no screens>` per transition | R | rare | [pohmd] 01; [con] G10 |
| P1-105 | FocusBorder.swift:88-93, 112-119; FocusBorderModel.swift:18-31 | The border hides for nine model reasons, a missing frame or id, or `windowNumbers` nil | `focus border hidden: <reason>` on change (`.debug`); `windowNumbers unreadable` notice | D/R | per focus change | [pohmd] 02, 03; [cdzd] 17; [con] G10 |
| P1-106 | LiveHUD.swift:40-54 | The HUD line is written after the `NSHostingView` sizing that has crashed koko | `announce start` breadcrumb before sizing | Y | per announce | [pohmd] 04 |
| P1-107 | DebugProbes.swift:50-135 | Probes have no logger; failures only on the HUD; a probe registers a bare Esc; `CancellationError` swallowed | `probe <name> <started/moved/failed AXError <c>/ended>` | Y | rare | [pohmd] 05, 18, 19, 20; [alms] 18 |
| P1-108 | Effect.swift:28; LiveHUD.swift:52 | HUD text is the only record of most refusals and is private | Reason code on `announce`; separate `announce reason <code>` line, never glued to `announce on` | Y | per announce | [cer] 03; [con] G12; [ped] 15; [pohmd] 11 |

#### K. App shell

| ID | Where | Silent today | Proposed line / fix | File | Volume | Source |
|---|---|---|---|---|---|---|
| P1-109 | DeleteConfirmation.swift:14, 23; DeleteConfirmationModel.swift:21-30, 47-49 | The alert never opens (nil model) or a confirmed Delete is dropped as stale | `delete not offered ws <id>: <reason>`; `delete confirmation stale ws <id>: <shown changed/destination changed/gone>` | Y | rare | [alms] 01; [cvm] 02, 03; [awbp] 14 |
| P1-110 | VariantDeleteConfirmation.swift:17-21 | A confirmed variant delete returns silently when the workspace is gone | `variant delete dropped: <reason>` | Y | rare | [alms] 02 |
| P1-111 | DisplaysPageView.swift:283-284 | The Replace confirmation is dropped when combination or profile changed | `arrangement replace dropped: <combination/profile> changed` | Y | rare | [asd] 03 |
| P1-112 | DisplaysPageView.swift:146, 151, 160, 252, 258, 306 | Display naming actions do nothing without an active profile | `display rule action dropped: no active profile` | Y | rare | [asd] 04 |
| P1-113 | WorkspacesPageView.swift:382-387 | The app chooser drops a pick silently | `app rule pick dropped: <reason>` | Y | rare | [awbp] 03 |
| P1-114 | NamePromptView.swift:46, 113-122 (not opened) | Confirming the name prompt can send nothing | `name prompt confirm ignored: <blank/unchanged>` | Y | rare | [awbp] 04 |
| P1-115 | NamePromptController.swift:45-51; NamePromptModel.swift:61-72 | A new-workspace prompt cancels a pending rename/template/variant prompt and its text | `name prompt superseded: dropped [<kinds>] by newWorkspace` | Y | rare | [awbp] 05; [cvm] 05 |
| P1-116 | NamePromptModel.swift:63-83; BuildModePanelModel.swift:76-78; BuildModePanelController.swift:28-48; NamePromptController.swift:79-87 | A prompt flag with a nil model, or build mode with no panel, leaves the UI stuck | `name prompt not shown kind <k>: <reason>`; `build panel hidden while building: <reason>` · `.error` | Y | rare | [awbp] 06; [cvm] 04, 06 |
| P1-117 | Engine+Rename.swift:10-14; StatusMenuModel.swift:295-301 | Rename… returns silently when the target display shows nothing; the target display is unrecorded | `rename not opened: target display <key/none> shows no workspace`; `rename opened ws <id> target <key>` | Y | rare | [cvm] 09; [peos] 26, 27 |

#### L. Core decisions

| ID | Where | Silent today | Proposed line / fix | File | Volume | Source |
|---|---|---|---|---|---|---|
| P1-118 | WorkspaceState+Observed.swift:56-59, 142; DisplayChange.swift:50-52; DisplayAssignment.swift:26 | A whole observation is ignored (locked, no displays, no main display) | `observation <n> ignored: <locked/no displays/no main display>` | Y | rare | [co] 01; [cwdi] 05 |
| P1-119 | Observed.swift:186-214, 386-416; Membership.swift:10, 25-33, 66-69 | A new window's fate and its binding (pid, CG id → key) are never recorded | `window <k> joined ws <id> member <m> display <d> pid <p> cg <wid> via <opened/rule/seat/fill/giveBack>`; `window pid <p> cg <wid> not tracked: <reason>` | Y | per new window | [co] 02, 03; [cam] 10, 20 |
| P1-120 | AppRules.swift:9-13, 89-120 | Whether a rule applied, why not, which display its switch used | `app rule window <k> -> ws <id> via <shown/preferred/target>` / `app rule skipped: <not normal view/prompt open/no workspace <num>/already shown>` (only when a rule exists) | Y | per ruled window | [cam] 08, 09 |
| P1-121 | Observed.swift:159-169, 345-347; WaitingPlaces.swift:106-132 | A window that goes leaves a waiting place or is forgotten | `window <k> gone -> <waiting place ws <id>/forgotten: <reason>>` | Y | per closed window | [co] 04; [cwdi] 02 |
| P1-122 | Observed.swift:353-360, 449-454, 691-694; Membership.swift:119-141 | A crossing is adopted, put back, kept hidden during show all, or ignored | `cross window <k> to display <d> -> <moved ws <a>-><b>/stayed ws <id>/put back/ignored: <reason>>` | Y | per crossing | [co] 05; [cam] 11 |
| P1-123 | Observed.swift:378-382, 471-487 | `putBack` done or refused (HUD text private) | `put back window <k> to display <d>` / `put back refused: <reason>` | Y | rare | [co] 06 |
| P1-124 | Observed.swift:375; Handle.swift:73-79 | Work deferred while the mouse is down or the desk unsettled | `observation <n> deferred: <mouse down/displays unsettled/reassert pending>` (once per stretch) | Y | per drag | [co] 07; [chs] 05 |
| P1-125 | Observed.swift:656-695, 709-717 | A moved window's placement follows or silently does not; a shown frame ignored; a crossing suppressed | `window <k> moved: placement <updated free/kept zone/ignored: <reason>>` | Y/D | per user move | [co] 08, 13 |
| P1-126 | Observed.swift:227-255, 332-342 | Native-tab swap accepted or rejected | `tab swap window <k> -> cg <wid> <accepted/rejected: <reason>>` | Y | rare | [co] 09 |
| P1-127 | Observed.swift:147, 364, 546-567, 636 | Left-alone flips, comebacks, and rescue's set | `window <k> <left alone/back>`; `rescue <n> windows [..]` | Y | rare | [co] 10 |
| P1-128 | Observed.swift:423-427, 640-648 | An escaped parked window and its re-park | `escaped window <k> re-parked` | Y | rare | [co] 11 |
| P1-129 | Observed.swift:205; Eligibility.swift:30-62 | Managed or not, and why | `window pid <p> cg <wid> eligibility <managed/minimized/settled/role/subrole/layer/small/not settable>` on change only | Y/D | per new window | [co] 12; [csrh] 11 |
| P1-130 | Observed.swift:134-145, 272, 287-293, 368-369; DisplayChange.swift:51-61, 139-180 | What the core made of a display change (baseline, arrangement picked per configuration, settled flags) | `display change <n>: displays <a> -> <b> configuration <id> arrangement <reused/new> per ws` | Y | rare | [co] 15; [cwdi] 06, 07 |
| P1-131 | WorkspaceState+Invariants.swift:5 (callers only in Tests); Membership.swift:45, 92, 104; Observed.swift:450, 473-474, 555, 711-713; ReadModel.swift:395-414; SettingsWindowModel.swift:709, 783 | The invariant checker never runs in production; orphan windows and missing members are swallowed by guards; read models pick "first" | Engine runs the check after state-changing events and after load: `invariant broken <name> [ids]` · `.fault`, once until cleared | Y | should be never | [co] 16; [chs] 01; [cwdi] 01; [cam] 12, 30; [cvm] 12; [cer] 13 |
| P1-132 | Switch.swift:37, 52-62, 119-124 | A switch to a workspace another display shows moves no window | `switch <n> ws <id> shown on <d>: focus only` | Y | per such switch | [chs] 08 |
| P1-133 | Switch.swift:69-80, 374-376; WorkspaceState.swift:142-161; CommandResolver.swift:81-90 | Which display a hidden workspace opens on | `switch <n> ws <id> display <d> via <shown/preferred/parked display/main fallback>` | Y | per switch | [chs] 09; [ccr] 11 |
| P1-134 | Switch.swift:449-455; Send.swift:205-222 | Which window takes focus after a switch, and the `activateKoko` fallback | `focus after <n>: window <k/koko> via <preferred/lowest key/none>` | Y | per switch | [chs] 10; [cvssz] 23 |
| P1-135 | Switch.swift:317-359 | `assertDesk`: windows skipped, kept, parked or restored | `assert <n> skipped [<k>:<reason>]` (the rest is in P1-08) | Y | per switch | [chs] 11 |
| P1-136 | Switch.swift:339-345, 399-433 | Restore frames: fallbacks, remaps, clamps | `restore window <k> frame <placement/remapped/clamped/fallback>` (frame priv) | D | per restore | [chs] 12 |
| P1-137 | Observed.swift:348-351, 808-816; focusedDisplay writes | The display the hotkeys act on changes with no record | `focus display <a> -> <b> by <click/activation/frontmost>` | Y | per change | [chs] 13; [co] 19 |
| P1-138 | Switch.swift:251-274 | `cancelNewWorkspace` refused silently (build mode stuck); members and places lost | `cancel new workspace <done/refused: <reason>> moved <m> dropped places <p>` | Y | rare | [chs] 15 |
| P1-139 | ProfileChoice.swift:11-26; DisplayProfile.swift:63-71; Engine.swift:493-501 | None, ambiguous and unchanged are one nil; a change is HUD-only; the Engine then rewrites `settings.activeProfile` | `profile <kept/changed <a>-><b>/none matched/ambiguous <k>> displays <n>` (indexes; names priv) | Y | rare | [cam] 13; [cdzd] 08; [pec] 07; [chs] 23; [cvm] 15 |
| P1-140 | ParkingGeometry.swift:24-44, 56-75; Switch.swift:374-390 | Park corner, the `?? .bottomRight` fallback when every corner is reached, the Zoom exception | `park window <k> display <d> corner <c> fallback <y/n>` (fallback at notice) | D/Y | per park | [csrh] 13; [chs] 20 |
| P1-141 | Fill.swift:20-24, 41-63, 115-125; RestoreBursts.swift:103-111 | Fill gates: a process excluded from bursts, candidates dropped (5 reasons), places not offered (3), desk not normal | `fill <n> skipped: <view/prompt/no main>`; per-candidate and per-place reasons `.debug`, counts at notice | Y/D | after relaunch | [cfar] 08, 09, 10, 11 |
| P1-142 | Fill.swift:128-149 | Which window filled which place (greedy) | `fill window <k> -> place <m> ws <id> by <frame/size/title/order>` | Y | rare | [cfar] 12 |
| P1-143 | Fill.swift:150-176, 194-221 | A pair skipped for a gone workspace (place kept); a stray's display picked with a main fallback; `keepFilledPlace` without `validUntil` | `fill skipped place <m>: ws gone`; `fill stray window <k> display <d> via <place/seat/zone/main fallback>` | Y | rare | [cfar] 13, 14, 15 |
| P1-144 | Fill.swift:242-284 | Six refusals for a returned place | `returned place <m> refused: <reason>` | Y | rare | [cfar] 16 |
| P1-145 | WorkspaceState+Variants.swift (cycle, choose, apply, activate guards) | Variant switch refusals | `variant <n> refused: <reason>` | Y | per press | [cvssz] 01 |
| P1-146 | WorkspaceState+Variants.swift (add, create, rename, delete guards) | Variant edit refusals | `variant edit refused: <reason>` | Y | rare | [cvssz] 02 |
| P1-147 | Variants.swift:47-98 | `activateVariant`: members skipped and the placement mapping | `variant <n> ws <id> <from>-><to> restored <r> skipped [<k>:<reason>]` | Y | per variant change | [cvssz] 03, 04 |
| P1-148 | Send.swift:37-96, 144-180 | Send refusals (front window, show all, `--window`) and the move outcome | `send <n> window <k> -> ws <id> <parked/shown>` / `send refused: <reason>` | Y | per send | [cvssz] 10, 11, 12, 13 |
| P1-149 | Zone.swift:14-16, 34-35, 63-68, 86-99 | Zone refusals and snap fallbacks | `zone <n> refused: <reason>`; `snap window <k> fallback <reason>` | Y | per press | [cvssz] 14, 15 |
| P1-150 | Seats.swift:7-37, 59-134 | Seat/unseat refusals and no-ops; seats lost by snap, free drop or reseat; seat routing of new windows | `seat zone <z> ws <id> <set/replaced/removed/noop/refused <r>>` (app priv); `seat lost: zone <z> ws <id> by <snap/free/reseat>` | Y | rare | [cvssz] 16, 17, 18, 19 |
| P1-151 | Seats.swift:177-223 | Gather empty for show all, no workspace, no layout | `gather <n> display <d> moved <m> from <k> ws` / `gather nothing: <reason>` | Y | rare | [cvssz] 21; [ccr] 14 |
| P1-152 | WaitingPlaces.swift:155-171 | Provisional places settled or expired and dropped | `place <m> <settled/expired> ws <id>` | Y | per close | [cwdi] 03; [co] 23 |
| P1-153 | DisplayAssignment.swift:32-48 | A returning workspace taken back, or replaced by a filler or minted one | `display <d> gets ws <id> via <returning/previous/filler/minted>` | Y | rare | [cwdi] 08 |
| P1-154 | Delete.swift:14-26, 57-77 | Delete refused (five rules); members and places lost | `delete <n> ws <id> refused: <reason>` / `delete ws <id> into <id> moved <m> lost places <p>` | Y | rare | [cwdi] 09, 10, 21 |
| P1-155 | MoveWorkspace.swift:10-13, 49-50, 87-88 | Move and swap refusals | `move workspace refused: <reason>` | Y | rare | [cwdi] 11 |
| P1-156 | WaitingPlaces.swift:11, 39-45 | `capturePlace`/`release` decisions | `place <m> <captured/released> window <k>` | D | per close | [cwdi] 12 |
| P1-157 | SavedArrangements.swift:84-91, 115-190; CommandResolver.swift:986-1010; SettingsWindowModel.swift:783-806 | Restore on display change: no profile vs none saved vs restored; aborted with no main display; per-display choice; skipped workspaces or variants; placements falling back to main | `arrangement <n> restore <no profile/none saved/aborted: no main/restored ws <r> skipped <s>>`; per display `display <d> slot <i> shows <a> want <b> -> <set/swap/kept: <reason>>` | Y | rare | [cam] 01, 02, 03, 04, 05; [ccr] 09; [cvm] 14 |
| P1-158 | Cycle.swift:10-29 | Cycle zone returns `[]` for eight reasons | `cycle zone <n> nothing: <reason>` / `cycled zone <z> <a> -> <b>` | Y | per press | [cam] 07 |
| P1-159 | Reorder.swift:9-14, 41-58 | Reorder and renumber refusals | `reorder <n> refused: <reason>` | Y | per press | [cam] 14 |
| P1-160 | Accordion.swift:149-155 | `setAccordion` refused (four reasons) | `set accordion refused: <reason>` | Y | per click | [cam] 16 |
| P1-161 | BuildMode.swift:77-118 | Template apply/choose: refused, hidden (deferred), windows skipped | `apply template ws <id> zones <z> remapped <m> skipped <a> <shown/hidden>` | Y | rare | [cam] 17 |
| P1-162 | BuildMode.swift:46-56 | Build mode entered, refused or left, and the build display | `build mode <entered display <d>/already/left/refused: <reason>>` | Y | rare | [cam] 18 |
| P1-163 | BuildMode.swift:130-135; ShowAll.swift:11-27 | A blank rename ignored with the prompt closed; show all refused while building | `rename ws <id> <applied/refused: blank/gone>`; `show all refused: building` | Y | rare | [cam] 19 |
| P1-164 | SlotRule.swift:45-102 | Display classification (UUID or name first match, a name arriving late, duplicates) | `display <d> classified <built-in/rule <i> by <uuid/name>/unclassified: <reason>>` on change | Y | rare | [cdzd] 09 |

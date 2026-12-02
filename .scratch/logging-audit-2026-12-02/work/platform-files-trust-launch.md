# Logging audit: platform-files-trust-launch

Slice: settings file, runtime state file, trust, accessibility entry reset, login item, single instance, boot session, native tiling, scheduler (all under `Sources/KokoPlatform/`).

Callers checked to judge consequences (outside the slice, not edited): `Engine+Settings.swift` (`writeSettings`), `Engine+RuntimeState.swift` (`readRuntimeState`, `startWrite`, `Self.log`), `Engine+VariantRecovery.swift` (`reportMirrorProblem`, archive), `Engine+Trust.swift` (`trustRead`), `KokoSpacesApp.swift` (load, show request), `KokoSpacesMain.swift`.

Facts that shape the gaps:
- None of this slice's loggers is an `EventLog`, so nothing here reaches the day files. `EventLogRecord.Category` has only `events` and `socket` (`Sources/KokoCore/EventLog/EventLogRecord.swift:10`). Every "reaches the day file: yes" below needs the lead's day-file path to accept the new category (or the line to be routed through `EventLog(.events ...)`).
- `Engine.trust` starts as `.untrusted` (`Engine.swift:30`), so `trustRead(false)` as the first reading returns at `Engine+Trust.swift:17` with no log. Launching without Accessibility is invisible today.
- `Engine.log` / `reportMirrorProblem` log the type and `NSError.code` only. For Swift error enums (`SettingsError`, codec errors) the NSError code is the case ordinal, so "SettingsError 1" says nothing. For a `CocoaError` the underlying POSIX errno (ENOSPC, EACCES) sits in `NSUnderlyingErrorKey` and is dropped.

## 1. Files read (all in full)

| File | Lines |
|---|---|
| Sources/KokoPlatform/Settings/LiveSettingsFile.swift | 177 |
| Sources/KokoPlatform/Settings/SettingsField.swift | 45 |
| Sources/KokoPlatform/RuntimeState/LiveRuntimeStateFile.swift | 38 |
| Sources/KokoPlatform/RuntimeState/RuntimeStateFile.swift | 17 |
| Sources/KokoPlatform/Trust/LiveSystemNotificationCenter.swift | 42 |
| Sources/KokoPlatform/Trust/LiveTrustSource.swift | 94 |
| Sources/KokoPlatform/Trust/SystemNotificationCenter.swift | 10 |
| Sources/KokoPlatform/Trust/TrustSource.swift | 9 |
| Sources/KokoPlatform/Setup/AccessibilityEntryResetter.swift | 17 |
| Sources/KokoPlatform/Setup/TCCAccessibilityEntryResetter.swift | 24 |
| Sources/KokoPlatform/LoginItem/LaunchAtLogin.swift | 69 |
| Sources/KokoPlatform/LoginItem/LiveLoginItemService.swift | 34 |
| Sources/KokoPlatform/LoginItem/LoginItemService.swift | 16 |
| Sources/KokoPlatform/Launch/InstanceDetector.swift | 11 |
| Sources/KokoPlatform/Launch/LiveInstanceDetector.swift | 26 |
| Sources/KokoPlatform/Launch/SingleInstance.swift | 22 |
| Sources/KokoPlatform/BootSession/BootSessionReader.swift | 38 |
| Sources/KokoPlatform/NativeTiling/DefaultsReader.swift | 5 |
| Sources/KokoPlatform/NativeTiling/LiveNativeTilingDetector.swift | 51 |
| Sources/KokoPlatform/NativeTiling/NativeTilingDetector.swift | 9 |
| Sources/KokoPlatform/NativeTiling/WindowManagerDefaults.swift | 13 |
| Sources/KokoPlatform/Scheduling/LiveScheduler.swift | 34 |
| Sources/KokoPlatform/Scheduling/ScheduledCall.swift | 5 |
| Sources/KokoPlatform/Scheduling/Scheduler.swift | 12 |

Total: 24 files, 818 lines. Protocol-only files (`RuntimeStateFile`, `SystemNotificationCenter`, `TrustSource`, `InstanceDetector`, `LoginItemService`, `DefaultsReader`, `NativeTilingDetector`, `ScheduledCall`, `Scheduler`, `SettingsField`) hold no system calls and need no log of their own; their live implementations carry the gaps.

## 2. Existing logs

Ten log call sites. All use a bare `Logger`; none reaches the day file.

| file:line | category | level | public part | private part | day file? | problem |
|---|---|---|---|---|---|---|
| LiveSettingsFile.swift:63 | settings | error | "hotkeys in settings unreadable, using the defaults: " + `String(describing: error)` | none | no | Never persisted though it explains a lost hotkey set. The decoding error text can echo a hand-typed value (an unknown modifier name), which SW-28 treats as user-typed text; low risk but the comment "never a path" is the only check. No schemaVersion or file size. |
| LiveSettingsFile.swift:68 | settings | error | "variants in settings unreadable, ignored: " + error text | none | no | Same: public error text; never persisted. Variants are dropped from the in-memory settings, and (see gap 02) the next save rewrites the file without them. |
| LiveSettingsFile.swift:82 | settings | error | "hotkeys in settings unusable, using the defaults: <name> uses a key koko cannot bind / has no modifier but shift / ..." | none | no | Fine text. Only the first problem is named. Never persisted. |
| LiveSettingsFile.swift:173 (via `log` at :143, :149, :165) | settings | error | message + error type + `NSError.code` | error text | no | Logged at :143 before the move is attempted, so "set aside" is claimed before it happened. Does not say whether the read or the decode failed. For `SettingsError.unsupportedSchemaVersion(n)` the code is an enum ordinal and `n` is lost. Success of the set-aside and of the replacement write is never logged. NSError domain and underlying errno missing. Never persisted. |
| TCCAccessibilityEntryResetter.swift:19 | setup | notice | "reset the Accessibility entry" | none | no | Logged right after `Process.run` returns, before `tccutil` has run. The exit status is never read, so a failed reset logs as success. Never persisted though it is a user action on the permission. |
| TCCAccessibilityEntryResetter.swift:21 | setup | error | "tccutil could not run: " + `localizedDescription` | none | no | No error code or domain. |
| LaunchAtLogin.swift:54 | login-item | error | "register|unregister failed: " + `localizedDescription` | none | no | No code/domain (SMAppService errors are told apart by code). Request itself and the resulting status are not logged. Never persisted. |
| SingleInstance.swift:15 | launch | notice | "another instance is running; asked it to show itself" | none | no | No pid of the running copy or of this copy; the second process exits at once, so only the unified log (about 16 h) holds it; the running instance's own line (KokoSpacesApp.swift:95, category app) is not in the day file either. |
| BootSessionReader.swift:18 | boot-session | error | "kern.bootsessionuuid unreadable, errno N" | none | no | Good (errno public). Falls back to id 0, which invalidates every stored binding, yet only the unified log records it. |
| BootSessionReader.swift:23 | boot-session | error | "kern.bootsessionuuid is not a uuid: <string>" | none | no | Good. Same persistence problem. |

Summary of problems: 6 sites with a real problem (:173 conflation and ordinal codes, TCC :19 false success, TCC :21 and LaunchAtLogin :54 missing code, SingleInstance :15 no pid and never persisted, :63/:68 public echo of user-typed text), plus the shared problem that none of them is persisted.

## 3. Gaps

Numbering: platform-files-trust-launch-NN. All new lines below use the file's existing logger unless said otherwise. "Day file" says whether the line should reach it.

### P1

**platform-files-trust-launch-01** (LiveSettingsFile.swift:100, `save`, `try? SettingsCodec.decode(existing)`)
- Silent today: when the on-disk `settings.json` exists but does not decode (hand edit with a typo, newer schema), the `try?` discards the error and `output` stays koko's in-memory settings; `bytes.write(to:options:.atomic)` then overwrites the file. Unlike `load` (which keeps a `.bad` copy), no copy is made and nothing is logged. This also happens after `load`'s `setAside` failed at :147, because the file is then still undecodable.
- Bug not diagnosable today: user edits `settings.json` while koko runs, saves a broken JSON, then changes a template in the Settings window; the whole hand edit is gone and no log says the file was replaced.
- Proposed line: category `settings`, level `.error`, `"settings.json on disk undecodable at save, replaced with koko's values: <type> <code> fields=<field list> bytes=<n>"`; private: error text. Keep the error type via `String(describing: type(of:))`, and for `SettingsError` / `DecodingError` also the description (case name and coding path, no values) as public, as :63 does.
- Day file: yes. Volume: rare.
- Suggested fix to consider (for the lead, not part of logging): set the file aside to `.bad` here too.

**platform-files-trust-launch-02** (LiveSettingsFile.swift:100, `save`)
- Silent today: `SettingsCodec.decode` swallows a `hotkeys` or `variants` entry that does not decode and gives the defaults/empty (the reasons come only from `decodeReportingHotkeys`, which `save` does not call). `onDisk` is then re-encoded, so a hand-edited hotkeys entry that `load` promised to keep ("the file keeps them, so the hand edit can be fixed", doc at :35-37) is rewritten with the default hotkeys by any unrelated save (for example a template change). Same for variants, and for unknown top-level keys (documented in :90, but unlogged).
- Bug not diagnosable today: "I fixed my hotkeys typo after the warning, but my other hotkey edits were reset to defaults after I toggled a template." No line says that a save rewrote them.
- Proposed line: switch to `decodeReportingHotkeys` in `save` and log `.error` `"settings save dropped an unreadable entry from the file: hotkeys=<yes|no> variants=<yes|no>: <error description>"` (same public rule as :63), once per save. Also at `.notice` when `onDisk` held keys koko does not know (list the top-level key names only if they are not user data; they are JSON keys, so private is safer: log only the count, `unknownKeys=<n>`).
- Day file: yes. Volume: rare.

**platform-files-trust-launch-03** (LiveSettingsFile.swift:146 `setAside`; LiveRuntimeStateFile.swift:35 `setAside`)
- Silent today: both remove an existing `.bad` before moving the new bad file there. Two corruptions in a row (or a downgrade then a corruption) destroy the first copy with no trace. The settings caller logs only a failure.
- Bug not diagnosable today: "my state.json.bad from last week is gone / the .bad does not hold what I edited". Nothing says a previous `.bad` was deleted or how old it was.
- Proposed lines: before the removal, `.notice` `"replacing the earlier <settings|state>.json.bad (<bytes> bytes, modified <seconds> s ago)"` (category `settings` / `runtime-state`); after the move, `.notice` `"<settings|state>.json set aside as .bad (<bytes> bytes)"`. File names are fixed strings, sizes are numbers; path stays out.
- Day file: yes. Volume: rare.

**platform-files-trust-launch-04** (LiveSettingsFile.swift:47-56 and :71-73 into `setAside` :142-155)
- Silent today: a settings file that is moved aside for being unsupported or unreadable yields the line at :143 with only "<type> <code>". Read failure (permission, I/O error: the good file is moved aside for a transient read error) and decode failure are not told apart; for `SettingsError.unsupportedSchemaVersion(n)` the code is an enum ordinal and the version `n` is lost; the bytes length and file existence are not logged; the line is written before the move happens.
- Bug not diagnosable today: after running an older nightly, all settings (templates, hotkeys, variants) reset to built-ins. The log shows "SettingsError 1" with no version, so you cannot tell a downgrade from a corrupt file, or that a transient EPERM on read caused a perfectly good file to be set aside.
- Proposed lines (replace the one at :143 with a staged pair): `.error` `"settings.json <read|decode> failed: <type> <domain> <code> underlying=<errno|none> schemaVersion=<n|unknown> bytes=<n|unknown>"`, then after the move and rewrite `.notice` `"settings.json set aside as .bad and built-in settings written"`. For `SettingsError`, add `String(describing: error)` public (`unsupportedSchemaVersion(5)` holds no user text). Private: `\(error)` as today.
- Day file: yes. Volume: rare (launch only).

**platform-files-trust-launch-05** (TCCAccessibilityEntryResetter.swift:18-19, `resetEntry`)
- Silent today: `Process.run` returns as soon as the process starts; the returned `Process` is discarded (`_ =`), the exit status and stderr are never read, and "reset the Accessibility entry" is logged anyway. A `tccutil` that exits non-zero (SIP-protected path, wrong bundle id because koko ran unbundled with the fallback id from `KokoSpacesMain`, TCC reset refused) looks like a success.
- Bug not diagnosable today: user clicks "Reset entry...", the log says reset, the setup window still says untrusted. Nothing shows `tccutil`'s status.
- Proposed lines: keep a `.notice` `"Accessibility reset requested"` at the click (replacing :19), then set `process.terminationHandler` that logs `.notice` `"tccutil exited status=<n> reason=<exit|uncaughtSignal>"`, `.error` when status is not 0. Own bundle id is koko's constant, but SW-28 lists bundle ids as private: put it private. Add error domain and code to :21.
- Day file: yes (permission actions are the first thing asked about after a nightly update). Volume: rare (user action).

**platform-files-trust-launch-06** (LiveTrustSource.swift:60-62, `start`; with Engine+Trust.swift:17)
- Silent today: the first reading is passed to `onChange`, but the Engine starts at `.untrusted`, so a first reading of false returns at the `guard` with no log, and `LiveTrustSource` itself logs nothing. A launch without Accessibility (the usual result after a nightly update changes the code signature) is not recorded anywhere; "granted" lines only show on the edge.
- Bug not diagnosable today: "koko did nothing after the update and the log is empty." There is no line proving koko started, read trust as false, and kept polling.
- Proposed line: category `trust`, `.notice`, `"trust first reading: trusted=<true|false>"` after `readTrust()` at :60. Add `.notice` `"trust changed: trusted=<bool> source=<start|notification|activation|poll>"` inside `read()` at :75 (the `now != isTrusted` branch), so the cause of each edge (see 07) is on record even if the Engine line exists.
- Day file: yes. Volume: once per launch plus each edge (rare).

**platform-files-trust-launch-07** (LiveTrustSource.swift:65-80, `scheduleReread` / `read` / `updatePoll`)
- Silent today: the system notification schedules one re-read 250 ms later (:67). If macOS has not updated `AXIsProcessTrusted` by then, `read()` sees no change and, because `updatePoll` cancels the poll while trusted (:84-86), nothing re-reads until koko next becomes active. A revocation is then missed (koko keeps trying AX calls that fail) and no line shows that the notification arrived and the re-read was unchanged. Coalescing (`pendingReread?.cancel()` at :66) is also unlogged.
- Bug not diagnosable today: "I removed koko from Accessibility and koko kept acting as if trusted for minutes." The log cannot show whether macOS posted the notification, whether the 250 ms re-read raced it, or whether polling was off.
- Proposed lines: `.notice` `"trust notification received; re-read in 250 ms"` at :52 (in the observer closure, or in `scheduleReread`); `.notice` `"trust re-read after notification: trusted=<bool> changed=<bool> poll=<on|off>"` in the scheduled closure at :69. If the lead accepts it, a design follow-up is a second, longer re-read, but that is not a logging change.
- Day file: yes. Volume: rare (the distributed notification is posted when an Accessibility entry changes).

**platform-files-trust-launch-08** (SingleInstance.swift:14-17 `launch`; LiveInstanceDetector.swift:15-25)
- Silent today: a copy that finds another instance exits after one `.notice` with no pid, no information about the running one, and only in the unified log (about 16 h). `isAnotherInstanceRunning` does not log which pids matched or whether they are terminated or still launching (`NSRunningApplication.isTerminated` / `isFinishedLaunching`), and `askRunningInstanceToShow` is fire-and-forget: if the running instance is hung or never handles the request, nothing records that. The running instance's reaction line (KokoSpacesApp.swift:95, category app) is also not in the day file.
- Bug not diagnosable today: "I opened koko and nothing happened / the login-item launch did nothing." The log cannot show that this launch was refused because pid 412 was alive but wedged, or because a previous copy was still quitting.
- Proposed lines: in `SingleInstance.launch` at :15, `.notice` `"launch refused: another instance pid=<pid> running (own pid=<pid>); asked it to show itself"`; in the detector, `.info` `"instance check: matches=<n> pids=<list> terminated=<list>"` (category `launch`; pids are public ids). At :19 add `.notice` `"launch: no other instance; starting pid=<pid>"`. Pass the requester pid in `userInfo` of the distributed notification (`["pid": ownPID]`) so the receiver (KokoSpacesApp.swift:95, outside the slice) can log `"show request from pid=<pid>"`.
- Day file: yes for the receiver's line (the running instance owns the day file; the refused copy exits without one). Volume: rare.

### P2

**platform-files-trust-launch-09** (LiveSettingsFile.swift:43-86 `load`; :48-53 absent-file branch)
- Silent today: a successful load logs nothing (schema version, bytes, counts, which hotkey set is in use), and the "no file, create it" branch logs nothing: which of the three `defaults` keys (`focusBorderColor`, `focusBorderWidth`, `barTopInset`) were present and copied is unrecorded, and so is the fact that a first-ever file was written (and under ADR-0009 those keys are never read again).
- Bug not diagnosable today: "my focus border color reset after the update." You cannot tell whether settings.json was absent (and the defaults key had no value) or present with the color missing.
- Proposed lines: `.notice` `"settings loaded: schemaVersion=<n> bytes=<n> templates=<n> appRules=<n> profiles=<n> variantWorkspaces=<n> hotkeys=<custom|default>"`; in the absent branch `.notice` `"settings.json absent: created from built-ins; imported defaults keys: focusBorderColor=<found|absent> focusBorderWidth=<found|absent> barTopInset=<found|absent>"`. Values themselves (colors) stay out (private if wanted). Counts only; active profile name is user-typed: private.
- Day file: yes. Volume: once per launch.

**platform-files-trust-launch-10** (LiveSettingsFile.swift:94-114 `save`, :113 atomic write)
- Silent today: a successful save logs nothing; which `fields` were taken from koko, whether the base was the disk merge, the recreated-because-missing case (:104-106, no file) or koko's own settings, and the byte count are all unrecorded. On failure, `Engine+Settings.swift:308` logs only a generic text plus `NSError.code`; the fields, the stage (read existing, create directory, encode, write) and the underlying errno are lost (`SettingsWritePreparationFailure.cause` keeps the cause but not the stage).
- Bug not diagnosable today: "I changed templates and after relaunch it is the old one" (write failed with ENOSPC or the file was read-only): the log has "Settings write failed (error 513)" with no field list, no errno, no stage.
- Proposed lines in `save`: success `.notice` `"settings saved: fields=<list> base=<merged|recreated-missing|recreated-undecodable|supplied> bytes=<n>"`; failure `.error` `"settings save failed at <read|createDirectory|encode|write>: <type> <domain> <code> underlying=<errno|none> fields=<list>"` (field names are fixed enum cases: public). Needs a stage tag on `SettingsWritePreparationFailure` or logging at each `try`.
- Day file: yes. Volume: per settings change or variant write, rare (user action rate).

**platform-files-trust-launch-11** (LiveSettingsFile.swift:117-123 `readVariantMirror`; :126-137 `archiveVariantFiles`)
- Silent today: both throw to `Engine+VariantRecovery`, which logs only a fixed string and `NSError.code` (`reportMirrorProblem`, :37-40). For `archiveVariantFiles`, which of the two sources failed (`state.json` or `settings.json`), at which step (read, write, read-back verify via `CocoaError(.fileWriteUnknown)` at :134) and what stays on disk (the doc says partial copies remain) is unknown. For `readVariantMirror`, a `variantsError` is a `DecodingError` whose code is meaningless.
- Bug not diagnosable today: "Variant recovery could not archive": no way to tell whether the copy of state.json or settings.json failed, or that the read-back compared different bytes.
- Proposed lines: per copied file `.notice` `"variant archive: copied <state|settings>.json bytes=<n> verified"`; on failure `.error` `"variant archive failed: file=<state|settings>.json step=<read|write|verify> <type> <code> underlying=<errno>"`; in `readVariantMirror` `.error` `"variant mirror read failed: <type> <code>"` plus the decoding error description public when it is a `DecodingError`. Archive folder is a UUID name (public is fine; the parent path is private).
- Day file: yes. Volume: rare.

**platform-files-trust-launch-12** (LiveRuntimeStateFile.swift:20-26 `read`, :28-31 `write`, :33-37 `setAside`)
- Silent today: `read` returns nil on `.fileReadNoSuchFile` with no trace (a fresh launch and a lost state.json look the same: the next line in the log is the launch). On success the byte count is unknown. `write` and `setAside` log nothing on success; failures are logged by the Engine with `Self.log` (type, code, private text) but not the stage (`createDirectory` vs `write` vs `removeItem` vs `moveItem`), the NSError domain or the underlying errno.
- Bug not diagnosable today: after a reboot every window is unbound: was `state.json` missing (nil) or did it exist and fail? No line shows "no state.json" or "state.json read, N bytes".
- Proposed lines (category `runtime-state`): `.notice` `"state.json read: <n> bytes"` or `"state.json absent: fresh launch"` in `read`; `.error` stage tag on a write failure in `write` (`"state.json write failed at <createDirectory|write>: <type> <domain> <code> underlying=<errno>"`), then rethrow so the Engine still logs. `setAside`: see 03.
- Day file: yes for read/absent/failures. Volume: once per launch; failures rare.

**platform-files-trust-launch-13** (LaunchAtLogin.swift:30, :46-59 `setEnabled`, :66-68 `refresh`)
- Silent today: the user's tick or untick is not logged (only a failure at :54, without code or domain); the status macOS settles on afterwards (`requiresApproval` is a normal outcome) is not logged; status changes seen on activation or menu open (user changed it in System Settings) are not logged; the status at launch (:30) is not logged.
- Bug not diagnosable today: "Launch at login is ticked but koko did not start at login": was it registered, did macOS answer requiresApproval, did the user turn it off in System Settings?
- Proposed lines (category `login-item`): `.notice` `"launch at login requested: enable=<bool> status before=<status>"`; after `refresh()` in `setEnabled`, `.notice` `"launch at login status after: <status>"`; failure line gets domain and code: `"<register|unregister> failed: <domain> <code> <description>"`; in `refresh()` `.notice` `"launch at login status changed: <old> -> <new> (<active|menu|request>)"` only when it changed (`.debug` for unchanged reads); at init `.notice` `"launch at login status at launch: <status>"`.
- Day file: yes. Volume: rare (user action; refresh logs only on change).

**platform-files-trust-launch-14** (LiveLoginItemService.swift:12-21 `status`)
- Silent today: `.notFound` and `@unknown default` are folded into `.notRegistered`. The raw `SMAppService.Status` is lost, so "not registered" cannot be told from "macOS has no login item for this bundle" (koko run outside its app bundle, or a moved app) or from a status added by a newer macOS.
- Bug not diagnosable today: "register() succeeded but status stays Not registered".
- Proposed line: `.notice` `"login item status unmapped: raw=<rawValue>"` for `@unknown default` (rare), and expose the raw value to `LaunchAtLogin` so the change line in 13 prints `raw=<rawValue>` (`.notFound` becomes `notFound`). Do not log inside the property for ordinary values: it is read on every menu open.
- Day file: yes for the unmapped case. Volume: rare.

**platform-files-trust-launch-15** (BootSessionReader.swift:14-27 `current`)
- Silent today: the success path logs nothing; the error paths log (:18, :23) but return id 0 without saying that this invalidates every stored binding. The id that gets compared against the runtime state's boot session is never in any log, so "same boot or new boot" cannot be checked after the fact.
- Bug not diagnosable today: window bindings dropped (or kept) after a restart, apps-come-back reboot tests (see the reboot test notes): you cannot tell whether koko saw a new boot session.
- Proposed line: `.notice` `"boot session id=<hex of the Int64>"` at :26; at :19 and :24 append `" (id 0: stored bindings will be treated as invalid)"` to the existing errors. The id is a hash of a kernel uuid, non-sensitive: public.
- Day file: yes. Volume: once per launch.

**platform-files-trust-launch-16** (LiveNativeTilingDetector.swift:31-33 `isTilingOn`, :45-50 `read`; WindowManagerDefaults.swift:10-12)
- Silent today: nothing is logged. Keys are "from memory" (comment at :11); `CFPreferencesCopyAppValue(...) as? Bool` returns nil both for an absent key and for a value that is not a Bool or an unreadable domain, and `?? true` (:32) turns that into "on". A wrong key name therefore always reads as "tiling on", and the status menu and setup window show the native tiling warning with no clue why.
- Bug not diagnosable today: "koko warns about macOS tiling although I turned it off."
- Proposed lines (category `native-tiling`): `.notice` in `read` on the first reading and on each change: `"native tiling on=<bool> keys: EnableTilingByEdgeDrag=<true|false|absent> EnableTopTilingByEdgeDrag=<...> EnableTilingOptionAccelerator=<...>"` (the key names are fixed); and in `WindowManagerDefaults.bool` `.info` `"defaults <key> has type <CFTypeID name> not Bool"` when the value exists but is not a Bool.
- Day file: yes for the notice. Volume: first reading plus changes (rare); `.debug` for each unchanged read (activation or menu open).

**platform-files-trust-launch-17** (AccessibilityEntryResetter.swift:13-16 `resetEntryAfterConfirming`)
- Silent today: a user who declines the confirm dialog leaves no trace; a confirmed reset is logged (weakly, see 05). The request and the answer are not logged.
- Bug not diagnosable today: "I pressed Reset entry and nothing happened": was the confirmation shown and cancelled?
- Proposed lines (category `setup`): `.notice` `"Accessibility reset: confirmed=<bool>"`. (The protocol extension has no logger; either add one here or log in the `SetupWindowView` caller.)
- Day file: yes. Volume: rare (user action).

**platform-files-trust-launch-18** (LiveTrustSource.swift:83-93 `updatePoll`)
- Silent today: polling starts when trust is read as false and stops on true; both transitions are unlogged, so you cannot tell whether koko is currently polling once a second.
- Bug not diagnosable today: companion to 07: "koko was untrusted but never noticed the grant": was the poll alive?
- Proposed lines: `.notice` `"trust poll started (every 1 s)"` when `poll` is first created at :88 and `.notice` `"trust poll stopped"` when cancelled at :85 (only if there was a poll). Never log per poll tick (1/s while untrusted): at most `.debug` `"trust poll tick trusted=<bool>"`.
- Day file: yes for start/stop. Volume: rare transitions.

### P3

**platform-files-trust-launch-19** (LiveTrustSource.swift:51-59, :73-80)
- Silent: re-read triggers (activation at :58, distributed notification at :52) and unchanged reads are not logged.
- Proposed: category `trust`, `.debug` `"trust read: trigger=<activation|notification|poll> trusted=<bool> changed=<bool>"` inside `read()`. Volume: per activation (user rate) and 1/s while untrusted: debug only.
- Day file: no.

**platform-files-trust-launch-20** (LiveSystemNotificationCenter.swift:20-24 `fire`, :31-41)
- Silent: add/remove observer, and each delivered distributed notification (the relay hops to the main queue; if the returned `Relay` is dropped by the caller the centre does not retain it and delivery silently stops).
- Proposed: `.debug` `"distributed observer added: <name>"` / `"removed"`, `.debug` `"distributed notification delivered: <name>"` in `fire`. Names are system constants: public. Volume: rare to occasional.
- Day file: no.

**platform-files-trust-launch-21** (LiveScheduler.swift:20-30)
- Silent: the one "drops work" branch is `guard !Task.isCancelled else { return }` at :29, a call cancelled while its wake-up waited for the main actor; plus the `catch { return }` at :23 (cancel before the delay ended). Both are by design, and a per-call line would flood (many timers). No identity is passed to the scheduler, so a log would be unlabeled.
- Proposed (optional): `.debug` `"scheduled call cancelled after its delay ended"` at :29, category `scheduler`; a useful version needs an optional `label:` parameter in `Scheduler.schedule`, which touches every caller.
- Day file: no. Volume: rare.

**platform-files-trust-launch-22** (LiveRuntimeStateFile.swift:28-31 `write`; LiveSettingsFile.swift:159-167 `write`)
- Silent: successful state.json writes (every non-title state change, so at user-action rate) and the first-launch settings write at :163.
- Proposed: `.debug` `"state.json written: <n> bytes"` (category `runtime-state`) and `.notice` `"settings.json written: <n> bytes"` for the launch-time write (category `settings`) only when it succeeds after set-aside or absence (the difference between "wrote built-ins" and "failed to write" matters; failure already logs at :165).
- Day file: no for the state write, yes for the launch-time settings write.

**platform-files-trust-launch-23** (LaunchAtLogin.swift:62-64 `openLoginItemsSettings`; :32-36 refresh observers)
- Silent: the user's click on the Login Items link and the refresh triggers.
- Proposed: `.info` `"opened Login Items settings"` (category `login-item`); `.debug` for unchanged refreshes.
- Day file: no. Volume: rare.

Not a gap (for completeness): `SettingsField.take` (SettingsField.swift:27-44) is pure; the field list logged by 02 and 10 covers its decisions. `KokoSpacesMain` fallback `bundleID` is outside the slice, but it influences 05 and 08 (an unbundled copy uses `dev.diegorv.koko-spaces`): worth one `.notice` at startup in the app layer.

Counts: P1 8, P2 10, P3 5, total 23.

## 4. Cross-cutting notes for the lead

1. File-error helper: three copies of "message: type code private-text" exist (`LiveSettingsFile.log` :170, `Engine.log` in `Engine+RuntimeState.swift:138`, `reportMirrorProblem`). Make one shared helper that emits public: type, NSError domain, code, the underlying POSIX errno (`NSUnderlyingErrorKey`), plus a stage string, with the text private. Swift error enums should be printed with `String(describing:)` public when they are koko's own (`SettingsError`, codec errors), since their NSError code is an ordinal.
2. Day-file reach: none of the slice's categories (`settings`, `runtime-state`, `trust`, `login-item`, `launch`, `boot-session`, `setup`, `native-tiling`) can reach the day files, because `EventLogRecord.Category` has two cases. The launch-time lines (settings loaded or set aside, state.json absent or read, boot session id, first trust reading, login item status, native tiling reading) are what answer "why did koko come up like this", and they are exactly the lines that fall out of the 16 h unified-log window. Consider either a general category in `EventLogRecord` or routing those lines through `EventLog(.events ...)`. The `launch` lines of a refused second copy cannot go to a day file from the refused process; the running instance must log the request (see 08).
3. Launch summary: a single `.notice` in `KokoSpacesApp.init` after load, pid, version, bundle id (private), boot session id, trust first reading, settings summary, state.json read result would be the anchor for the other launch lines. Several of the P1 gaps above are one line each at launch.
4. Set-aside and replace-without-copy are the data-loss spots: `.bad` replaced without notice (03) and `save` overwriting an undecodable file without a `.bad` (01, 02). Worth one test or at least a log assertion each.
5. `Process.run` fire-and-forget (05) is the only subprocess in the slice; any similar later use should log the exit status.
6. Polling and per-activation reads (trust poll 1/s, native tiling and login item reads on every menu open and activation) need a "log on change, debug otherwise" rule; none of the P1/P2 lines above are per frame or per mouse move.
7. `SingleInstance` launches before the event log exists; keep its lines to `launch` and let the running instance log what it receives (08).

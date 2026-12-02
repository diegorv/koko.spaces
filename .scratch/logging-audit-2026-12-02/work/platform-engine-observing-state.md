# Logging audit: platform-engine-observing-state

Slice: Engine+Observing, Engine+RuntimeState, Engine+VariantRecovery, Engine+Menu, Engine+Rename (Sources/KokoPlatform/Engine/).
Context files read for accuracy (not audited): Engine.swift (process, init, answer, isReadBeforeKokoParked), EventLogLine.swift, EventLog.swift, Engine+Settings.swift, Engine+Launch.swift, Engine+Trust.swift, Engine+Variants.swift (closePrompts), EffectDispatcher.swift (focus feedback), LiveWindowSystem.swift (observe, windowIDs), LiveHUD.swift (announce), e2e/src/oracles/events.ts (line regexes).

## 1. Files read

| File | Lines (read in full) |
|---|---|
| Sources/KokoPlatform/Engine/Engine+Observing.swift | 160 |
| Sources/KokoPlatform/Engine/Engine+RuntimeState.swift | 162 |
| Sources/KokoPlatform/Engine/Engine+VariantRecovery.swift | 136 |
| Sources/KokoPlatform/Engine/Engine+Menu.swift | 36 |
| Sources/KokoPlatform/Engine/Engine+Rename.swift | 28 |
| Total | 522 |

Shape of the slice: there is no `try?` in it. Catches: RuntimeState:20, :24, :93, :121; VariantRecovery:65, :108 (plus Engine+Settings:311 which calls the slice's `reportMirrorProblem`). Early returns that drop work: Observing:30-31, 34-41, 78, 80, 82-89, 120, 150, 152, 154-156; RuntimeState:45, 112, 116; VariantRecovery:49-51, 56, 83, 94, 104, 111, 115, 117, 127, 129, 132; Menu:7; Rename:11, 19. None of the early returns writes a log line today.

## 2. Existing logs

All six log calls use a bare `Logger`. None goes through `EventLog`, so none reaches the day files. The only slice code that reaches a day file indirectly is `hud.announce` (VariantRecovery:62, :69, :103), which LiveHUD logs through `EventLog(.events)`: the day file gets `announce on <screen>` and the text stays private, so the file cannot say what the user was told.

| file:line | category | level | public part | private part | day file? | problems |
|---|---|---|---|---|---|---|
| Engine+RuntimeState.swift:21 via helper :138-144 | runtime-state | error | "runtime state unreadable, set aside", error type name, `NSError.code` | the error's description | no | Cannot tell a read failure from a decode failure (one `do` covers `read` and `decode`). A decode failure's `code` (DecodingError is bridged to a Cocoa code) hides which key or which schema version failed. No domain next to `code`, so code 4 or 513 is ambiguous (Cocoa vs POSIX). Never persisted although a set-aside state.json is the most important launch decision. |
| Engine+RuntimeState.swift:25 via helper | runtime-state | error | "runtime state not set aside", type, code | description | no | Same: no domain, not persisted. |
| Engine+RuntimeState.swift:95 via helper | runtime-state | error | "runtime state not written", type, code | description | no | One catch covers `encode` and `runtimeStateFile.write`, so an encoding bug and a disk-full look alike. No event index, no timestamp of the last good write. Not persisted. |
| Engine+RuntimeState.swift:123 via helper (logger passed) | bar-snapshot | error | "bar snapshot not written", type, code | description | no | Same as above; the bar silently shows an old desk after it. |
| Engine+VariantRecovery.swift:39 (`reportMirrorProblem`; called from :70, :109 and Engine+Settings.swift:311) | variant-recovery | error | the action sentence and `code` | none | no | Only the code: no error type, no domain, and the real error is dropped entirely (no private part). The same sentence is also the HUD text, so a HUD-only reader sees it but the day file does not. Not persisted. The Settings:311 caller passes `preparationFailure?.cause ?? error`, so a "preparation failure" vs "write failure" distinction is lost too. |
| Engine+VariantRecovery.swift:63 | variant-recovery | notice | "Variant recovery copies: " + (ambiguous workspace numbers sentence) | the archive path | no | Good split (path private). The category is not persisted, and the file name is not kept public, so after the fact no one can say which archive folder to open (the private part is gone after about 16 h). |

Not slice code but relevant: Engine.swift:218 (`observing` category, notice) is the default `leftAtParkPoint` log; it never reaches the file either.

Findings about the existing lines in one sentence each: every error line misses the error domain; `reportMirrorProblem` is the weakest (code only); none of the six reaches the day files; the success path of every write is silent.

## 3. Gaps

Notation: "events" means the Engine's own `eventLog` (`EventLog(.events)`), the only handle in these files that reaches the day files. New texts must not begin with `#`, `hotkey `, `url `, `announce on` or `dropped park of window` (e2e oracle regexes in e2e/src/oracles/events.ts:38-41). I did not check how the oracle treats a line that matches none of them. Windows are written `window <rawValue>` and displays `display <key>`, as the existing lines do. Where I say "level .debug" the line is not kept in the day file by design.

### P1

**platform-engine-observing-state-01** | Engine+RuntimeState.swift:83 | `startWrite` (inside the write task)
- Silent today: `guard !mirrors.blocked, await settleUncertainMirror() else { return false }` skips the state.json write with no trace. The skip also makes the snapshot write skip (`stateWrite.value` is false, :116) and, at quit, leaves `cleanShutdown` unwritten.
- Undiagnosable bug: after one failed archive or an unsettled variant mirror, state.json stops updating for the rest of the run. After the next reboot koko restores from a stale file (or treats the quit as a crash) and the owner sees windows placed as they were hours ago, with the log showing only `processed` lines that look normal.
- Line: events, `.error`, `runtime state write skipped: mirror blocked` or `runtime state write skipped: mirror uncertain, not settled` (pick by cause), followed by `launched \(Bool) cleanShutdown \(Bool)`. Private: none.
- Day file: yes. Volume: once per skipped write while degraded (per state change, a few per minute at most). Rate-limit: log the first skip at `.error`, later skips at `.debug` with a running count `skipped \(n)`.
- P1.

**platform-engine-observing-state-02** | Engine+RuntimeState.swift:16-29 | `readRuntimeState`
- Silent today: `read()` returning nil (no file) returns nil with no line; a successful decode logs nothing. Read failure and decode failure share one catch and one line; the schema version is never logged.
- Undiagnosable bug: "koko started fresh and forgot my workspaces". The log cannot tell: first launch, file deleted, file unreadable (permission), file undecodable (newer schema), or a boot-session change that discarded it later.
- Lines (events): 
  - `.notice` `runtime state: no file, launching fresh`
  - `.notice` `runtime state read: \(bytes) bytes, workspaces \(n), windows \(m), cleanShutdown \(Bool)` (numbers from the decoded `WorkspaceState`; the version number too if the codec exposes it)
  - `.error` `runtime state unreadable at read: \(domain) \(code)`, and `.error` `runtime state undecodable: \(type) \(code) \(codingPathKeys)` where `codingPathKeys` is the DecodingError's coding path joined with `.` (schema keys, not user data), then `set aside: yes|no`.
  - Private: the error description.
- Day file: yes. Volume: once per launch. P1.

**platform-engine-observing-state-03** | Engine+RuntimeState.swift:21, 25, 95, 123 and :138-144; Engine+VariantRecovery.swift:37-40 | `Engine.log(_:_:to:)`, `reportMirrorProblem`
- Silent today (for the file): every persistence failure stays in the unified log, where it ages out in about 16 h; `reportMirrorProblem` writes only the code.
- Undiagnosable bug: the owner reports on Monday that "settings were lost on Saturday"; the Saturday write failure is gone, and the code alone (say 4) cannot be placed in a domain.
- Proposal: one shared helper (see section 4) that writes to `eventLog` at `.error`: `\(message): \(type) \(domain) \(code)` with the description private. Message texts: `runtime state not written (encode)` vs `runtime state not written (write)` by wrapping the two awaits in separate do blocks or tagging the stage; `bar snapshot not written (encode|write)`; `runtime state not set aside`; `variant mirror problem: <action sentence>`. For `reportMirrorProblem` keep the action sentence public (it is a constant) and add type and domain, and the real error as private.
- Day file: yes. Volume: rare (failures only). P1.

**platform-engine-observing-state-04** | Engine+RuntimeState.swift:116 | `startSnapshotWrite`
- Silent today: `guard await stateWrite.value else { return }` skips the bar snapshot when the state write failed or was skipped; no line. :118 also skips an unchanged snapshot silently.
- Undiagnosable bug: the bar (a separate app) shows the old active workspace after a switch; the log shows the switch fine and no snapshot failure, so one cannot tell if the snapshot was never attempted.
- Line: events, `.error` `bar snapshot skipped: state write did not succeed`; and `.debug` `bar snapshot unchanged, not written`.
- Day file: the first yes. Volume: rare; the second per desk-affecting event. P1.

**platform-engine-observing-state-05** | Engine+VariantRecovery.swift:92-112 | `settleUncertainMirror`
- Silent today: line 94 (`mirrors.files` or `mirrors.durable` nil) returns false with no line; the three outcomes at :97-107 (disk equals desired: confirmed; disk equals old confirmed: the write did not land; otherwise a conflict) are not logged; the conflict branch (:103-104) only shows a HUD sentence (private text in the log) and returns false, which then triggers gap 01 for every later write.
- Undiagnosable bug: "my renamed variant came back with the old name after relaunch": nothing says whether the settings write landed after the reported failure, or whether a conflict froze persistence.
- Lines (events): `.notice` `variant mirror settled: disk holds the new definitions` / `variant mirror settled: disk holds the old definitions, write did not land` / `.error` `variant mirror conflict: disk differs from both; persistence held`; `.error` `variant mirror cannot settle: no settings files or no durable mirror`. Add `receipt \(id8)` (first 8 chars of the receipt UUID, an id, public).
- Day file: yes. Volume: rare (only after a failed settings write). P1.

**platform-engine-observing-state-06** | Engine+VariantRecovery.swift:44-80 | `prepareVariantLaunch`
- Silent today: the decision of the reconciliation is not logged: whether an intent was found, whether `variantMirrorReceipt` matched, which side won, how many edits go back to the core, whether archive was needed. `reconciliation.archive == false` (the common path) and a `nil` runtime state (:49-51) leave nothing. :56 `let files = mirrors.files` nil also skips the archive silently.
- Undiagnosable bug: "a variant I edited in Settings.app was undone at launch" (a lost setting): the owner and the log cannot tell whether koko took the state.json side or the settings.json side.
- Line (events, `.notice`): `variant reconcile: intent \(found|none) receipt \(match|differs|none) archive \(yes|no) edits \(n) ambiguous \(numbers or none) settingsVariants \(n) stateVariants \(m)`. Public: numbers only. Add `.error` `variant reconcile: archive needed but no settings files` for the nil-files case.
- Day file: yes. Volume: once per launch (or once per first settings write before launch). P1.

**platform-engine-observing-state-07** | Engine+VariantRecovery.swift:65-72 | `prepareVariantLaunch` catch
- Silent today (beyond gap 03): `mirrors.blocked = true` is a state transition that disables every later state and settings write and aborts the launch (Engine+Launch.swift:33 `guard !mirrors.blocked else { return }`, silent as well). Only the HUD and the code-only error line record it.
- Undiagnosable bug: "koko came up with no workspaces and never recovered": nothing in the day file says the engine is blocked.
- Line (events): `.fault` `variant recovery blocked: archive of state.json and settings.json failed; launch aborted, writers closed` with `\(domain) \(code)`. Private: description.
- Day file: yes. Volume: rare. P1.

**platform-engine-observing-state-08** | Engine+Observing.swift:82-89 | `requestScan` task, `guard let observation else`
- Silent today: the window list could not be read: the scan ends, `observedWindowIDs` is reset to `[]`, the core hears nothing, a pending activation waits. No line.
- Undiagnosable bug: windows stop being tracked (a window opened, nothing parked it or placed it) for minutes; the log has no `observed` line and no reason. (The launch's retry loop, Engine+Launch.swift:61, is equally silent; that file belongs to another slice.)
- Line (events): `.error` `scan failed: window list unreadable; pending activation \(pid or none)`.
- Day file: yes. Volume: rare; at most once per scan request while the list stays unreadable (edge-trigger it: log the first failure and the recovery `scan recovered after \(n) failures`). P1.

**platform-engine-observing-state-09** | Engine+Observing.swift:152 | `checkWindowList` (`windowSystem.windowIDs()` nil)
- Silent today: nil means CoreGraphics gave no list this tick; the tick returns, and the next one asks again. Forever, if it keeps failing, with no trace.
- Undiagnosable bug: the 2 s window-id check is blind (a new window is never noticed unless an AX notification triggers a scan) and nobody knows.
- Line (events): edge-triggered: `.error` `window-id check: list unreadable (tick \(n) in a row)` on the first failure and every 30th; `.notice` `window-id check: list readable again after \(n) ticks`.
- Day file: yes. Volume: rare. P1.

**platform-engine-observing-state-10** | Engine+Observing.swift:154 | `checkWindowList` (`!isScanInFlight`)
- Silent today: a tick that finds a scan in flight does nothing. The doc comment says a hung app can hold a scan longer than the interval and then "keeps every window out"; there is no trace of it.
- Undiagnosable bug: "a new window was never moved to its zone while app X was beeping/hanging": the log has nothing between the last `observed` line and the user's complaint.
- Line (events): `.notice` `scan in flight for \(seconds) s, window-id check skipped` once the scan has been in flight over 2 intervals (4 s), then every 10 s; and `.notice` `scan finished after \(seconds) s` when a scan that was in flight over 4 s ends. Needs a stored scan start time (the Engine's `scheduler.now` at `requestScan`). Public: numbers only.
- Day file: yes. Volume: rare (hangs only). P1.

**platform-engine-observing-state-11** | Engine+Observing.swift:30-31, 34-41 | `acceptForeground`
- Silent today: two guards drop the foreground confirmation with no line. First: not trusted, session locked, a newer app activation arrived (`notice.order != latestAppActivationOrder`), or the frontmost PID at scan time is not the notified pid. Second: `possibleFeedback` (the activation is taken as the echo of koko's own focus call), koko itself, no frontmost window, `isReadBeforeKokoParked`, the window not tracked, or tracked but not shown. Only when everything passes does `discardPendingFocus` run.
- Undiagnosable bug: "I clicked another app and koko pulled the focus back to the old window" (or "koko ignored my click"): which guard decided is invisible, and the `activated` line carries no pid or window.
- Lines (events): `.debug` `foreground ignored pid \(pid): <reason>` where reason is one of `not trusted`, `session locked`, `newer activation`, `frontmost is pid \(other)`, `own focus feedback`, `koko itself`, `no frontmost window`, `read before park`, `window not tracked`, `window not shown`. Outcome when accepted: `.notice` `foreground accepted pid \(pid) window \(id): pending focus discarded except window \(key)`. Window ids and keys are public in the existing lines.
- Day file: the accepted line and the two reasons `own focus feedback` and `read before park` yes at `.notice`; the rest `.debug`. Volume: per user app switch (a few per minute). P1.

**platform-engine-observing-state-12** | Engine+Observing.swift:78, 80, 131-135 | `requestScan` task, `stopWindowListCheck`
- Silent today: a scan cancelled before it starts (:78) or after its read (:80) vanishes; `stopWindowListCheck` clears `activationAfterScan`, `activationNoticeAfterScan` and `latestAppActivationOrder` with no line. A newer request keeps `activationAfterScan`, but a revocation drops it.
- Undiagnosable bug: an activation, or an observation with a new window, was lost with no `observed` line; was it superseded (harmless) or dropped by a revoke (a real loss)?
- Lines (events): `.debug` `scan superseded (\(before start|after read))`; `.notice` `scan cancelled by services stop; dropped pending activation pid \(pid or none)`.
- Day file: the second yes. Volume: first per scan burst, second rare. P1.

**platform-engine-observing-state-13** | Engine+Observing.swift:36 calls `isReadBeforeKokoParked`; the drop itself is Engine.swift:417-419 (outside the slice, flagged for the lead) | `process`
- Silent today: an `activated` read before koko parked its window is turned into zero effects; the `processed` line shows `activated ... effects 0`, identical to a normal no-op, at `.debug`.
- Undiagnosable bug: "I switched, the app's old window got focus and the workspace did not follow" vs "koko correctly ignored a stale read".
- Line (events): `.notice` `activation dropped: window \(key) was parked by event #\(parkedAt) after the scan was asked at #\(askedAt)`.
- Day file: yes. Volume: rare to per app switch. P1.

### P2

**platform-engine-observing-state-14** | Engine+Observing.swift:154-157 | `checkWindowList` (the diff that triggers a scan)
- Silent today: the 2 s check requests a scan because the id set changed; the size or content of the change is not recorded, so no line says why this `observed` happened.
- Undiagnosable bug: a flicker of park/restore on every tick because a transient window (a tooltip, a menu) keeps changing the id set, or the opposite: a real window never appearing in the set.
- Line (events): `.notice` `window-id check: ids changed (+\(added) -\(removed), \(total) now); scan requested`.
- Day file: yes. Volume: per window-set change; typically a few per minute, bursts when an app opens many windows. Lead may lower to `.debug` if too noisy. P2.

**platform-engine-observing-state-15** | Engine+Observing.swift:93-98 | `requestScan` task (the `activated` it sends)
- Silent today: the pid substitution `observation.frontmostPID ?? pid` and the focused window are not logged; `activated` appears as `activated` only (EventLogLine.kind: no pid, no window).
- Undiagnosable bug: the MVP 03 Issue 18 family (pid paired with another app's window).
- Line (events): `.notice` `activation sent pid \(sent) (asked for \(asked)) window \(id or none) asked at event #\(askedAt)`. Volume: per app switch. Day file: yes. P2.

**platform-engine-observing-state-16** | Engine+Observing.swift:22-25, 68-72 | `requestScan(after:)`, `requestScan(thenActivate:)`
- Silent today: a newer request overwrites `activationAfterScan` (the earlier pid is lost) and `activationNoticeAfterScan` (the earlier notice is lost); `activationAskedAt` is kept from the first. None is logged.
- Undiagnosable bug: Finder's late no-window focus change replaced the real app's activation (the case the doc comment describes).
- Line (events): `.debug` `activation request replaced: pid \(old) -> \(new) (asked at event #\(askedAt))` and `.debug` `foreground notice replaced: order \(old) -> \(new)`. Day file: no. Volume: per app switch burst. P2.

**platform-engine-observing-state-17** | Engine+Observing.swift:79-92 | `requestScan` task completion
- Silent today: the duration of the scan and which apps did not answer. `observeNow` takes `windowSystem.observe`, which builds per-app answers; a hung app only shows indirectly. The `observed` line has no windows or apps count.
- Undiagnosable bug: "windows of app X were never restored after a wake": no record that X was unanswered.
- Line (events): `.debug` `scan done: \(windows) windows \(apps) apps \(unanswered) unanswered in \(ms) ms`, and `.notice` `scan slow: \(ms) ms, \(unanswered) apps unanswered` when over 1000 ms or any app is unanswered. Bundle ids and names stay out (private per SW-28); log the pid list only if the lead wants it: `unanswered pids \(pids)`. Check `Observation.apps[].answer` for the right "unanswered" case. Day file: the notice yes. Volume: scan per event; the notice rare. P2.

**platform-engine-observing-state-18** | Engine+Observing.swift:119-136 | `startWindowListCheck`, `stopWindowListCheck`
- Silent today: starting (and the silent guard at :120 for a second start) and stopping the 2 s timer; what was cancelled (scan in flight, pending activation).
- Undiagnosable bug: after a revoke/grant cycle, scanning never resumed, and the existing `trust` category line is not in the day file.
- Line (events): `.notice` `window-id check started` / `window-id check already running` (`.debug`) / `window-id check stopped (scan in flight: \(Bool))`. Day file: yes. Volume: per trust change. P2.

**platform-engine-observing-state-19** | Engine+RuntimeState.swift:39-101 | `persist(after:from:)`, `startWrite`
- Silent today: successful writes. Nothing records when state.json was last written, by which event, how big, or whether `cleanShutdown` was true. The `.none` branch with a changed target workspace starts a snapshot-only write silently (:50-58).
- Undiagnosable bug: after a crash or reboot, "how stale was state.json?" (the reboot tests in memory rely on this).
- Lines (events): `.notice` `runtime state written: \(bytes) bytes after event #\(index) in \(ms) ms cleanShutdown \(Bool) launched \(Bool) intent \(id8)`; `.debug` `snapshot-only write: target workspace changed`. For the write the index needs passing from `process` (add a parameter or store `handledEventCount`). Day file: yes for the first. Volume: per persisted state change (a few per minute, bursts at a switch). Lead may lower to `.debug` if too noisy. P2.

**platform-engine-observing-state-20** | Engine+RuntimeState.swift:118-127 | `startSnapshotWrite` success
- Silent today: the snapshot write succeeded and `deskChangeNotifier?.post()` fired (the bar's only wake-up).
- Undiagnosable bug: "the bar did not update": the log cannot tell whether the post happened.
- Line (events): `.notice` `bar snapshot written \(bytes) bytes; desk change posted` (or `... no notifier` at `.debug`). Day file: yes. Volume: per desk change. P2.

**platform-engine-observing-state-21** | Engine+VariantRecovery.swift:114-135 | `scheduleMirrorRetry`, `retryVariantMirror`
- Silent today: the guards at :115 (retry already scheduled or intent already retried or the state is shut down), :117, :127 (not launched or blocked), :129 (settle failed), :132 (nothing to publish); the timer fire and the result.
- Undiagnosable bug: "the variant rename never reached settings.json": was a retry scheduled? Did it run? Was it skipped because `retryForID == id` (only one retry per intent)?
- Lines (events): `.notice` `variant mirror retry scheduled in 1 s for intent \(id8)`; `.debug` `variant mirror retry not scheduled: <already scheduled|already retried|shut down>`; `.notice` `variant mirror retry: <skipped: not launched|blocked | skipped: cannot settle | runtime write first | nothing to publish | settings write started>`. Day file: the notices yes. Volume: rare. P2.

**platform-engine-observing-state-22** | Engine+VariantRecovery.swift:84-88 | `confirmVariantMirror`
- Silent today: the receipt is stored into `settings` only if `settings.variants == projection.definitions`; otherwise it is withheld with no line.
- Undiagnosable bug: next launch the receipt does not match and a reconcile archive appears with no explanation (links to gap 06).
- Line (events): `.debug` `variant mirror confirmed: receipt \(id8) stored in settings | withheld, settings edited meanwhile`. Day file: no. Volume: rare. P2.

**platform-engine-observing-state-23** | Engine+VariantRecovery.swift:63 | archive success line
- Add an events copy of the existing notice without the path: `.notice` `variant recovery archived the pair; ambiguous workspace numbers \(list or none)` and the archive folder's last path component public (a timestamp name, not a user path) if it has no user data. Day file: yes. Volume: rare. P2.

**platform-engine-observing-state-24** | Engine+Menu.swift:6-9 | `choose(_:)`
- Silent today: the origin of the event. `url` and `hotkey` have input lines (EventLogLine.url, .hotkey); a menu click has none, so a `processed` line cannot be traced to the status menu. `item.action == nil` returns silently (the app handles the item).
- Undiagnosable bug: "the menu item did nothing": no line says it was clicked.
- Line (events): `.notice` `menu \(kind(action))` using a new `EventLogLine.menu(_:)` beside `url` and `hotkey` (the `kind` function is private to EventLogLine). For a nil action: `.debug` `menu item without event`. The e2e `input` regex only matches `hotkey|url`, so a `menu ` line is not mistaken for one (check the oracle's handling of unmatched lines). Day file: yes. Volume: per user click. P2.

**platform-engine-observing-state-25** | Engine+Menu.swift:18-35 | `saveArrangementFromMenu`, `applyArrangementFromMenu`
- Silent today: the outcome. Save: `.mutation` (message list to the HUD), `.failure` (HUD text) and the `.ping ... .arrangement` cases (`break`) leave no line; the HUD line in the file has no text. Apply: a refusal is only a HUD string; success is silent. `changeArrangement` (Engine+Settings.swift:189) throws away `failure.code`.
- Undiagnosable bug: "Save Arrangement from the menu did nothing / said refused": the file shows `announce on <screen>` and nothing about why.
- Lines (events): `.notice` `menu save arrangement: saved (\(messages) messages)` or `menu save arrangement: refused \(failure.code)` with the message private; `.notice` `menu apply arrangement: refused \(code)` (private: message) or `... applied`. The success of apply is also the `applyArrangement` processed line, so say only the refusal there. Public: the code enum, counts. Private: failure.message (can name a profile). Day file: yes. Volume: per user click. P2.

**platform-engine-observing-state-26** | Engine+Rename.swift:10-12 | `openRename`
- Silent today: `guard let target = state.targetWorkspace else { return }`: Rename… does nothing, no trace. Also `closePrompts()` silently closes any open template, variant or rename prompt.
- Undiagnosable bug: "Rename… in the menu does nothing" (display shows no workspace, or the target display is wrong on a second monitor; multi-display is untested per owner notes).
- Line (events): `.notice` `rename ignored: target display shows no workspace`; `.notice` `rename prompt opened for workspace \(id) on display \(key)`. Day file: yes. Volume: per user click. P2.

**platform-engine-observing-state-27** | Engine+Rename.swift:18-21 | `confirmRename`
- Silent today: `guard let workspace = renaming else { return }`: a confirm with no open prompt (the prompt was closed by `closePrompts` or the build-mode close in `process`) drops the typed name silently. The name is never logged (correct, private) and not even its length.
- Undiagnosable bug: "I renamed a workspace and it kept the old name".
- Line (events): `.notice` `rename dropped: no rename prompt open`; on success `.notice` `rename confirmed for workspace \(id), name length \(n)` (private: none; the name itself stays out). Day file: yes. Volume: per user action. P2.

### P3

**platform-engine-observing-state-28** | Engine+Observing.swift:13-19 | `appActivationReceived`
- Silent today: the receipt of every NSWorkspace activation: pid, order, whether it matched koko's own focus (`consumeFocusFeedback`), `completedFocusCount`.
- Line (events): `.debug` `activation notice pid \(pid) order \(order) feedback \(Bool) completedFocus \(n)`. Day file: no. Volume: per app switch. P3.

**platform-engine-observing-state-29** | Engine+RuntimeState.swift:44-47, 60-62, 131-134 | `persist` (titles only), `cancelTitleWrite`
- Silent today: a title-only change is scheduled 3 s ahead, coalesced into the pending one, flushed on session lock, or cancelled by a full write.
- Line (events): `.debug` `title write scheduled in 3 s` / `title write coalesced` / `title write flushed: session locked` / `title write cancelled by full write`. Day file: no. Volume: per title change (can be many per second for terminal titles: keep at `.debug`). P3.

**platform-engine-observing-state-30** | Engine+RuntimeState.swift:84-92 | intent and base choice
- Silent today: `id` reuse versus a new UUID, and `base` kept versus advanced (`mirrors.confirmed.definitions == desired.definitions`).
- Line (events): `.debug` `runtime state intent \(id8) \(reused|new) base \(kept|advanced)`. Day file: no. Volume: per write. P3. Folds into gap 19's line if the lead prefers fewer lines.

**platform-engine-observing-state-31** | Engine+Rename.swift:25-27, Engine+Menu.swift:7 | `cancelRename`, nil-action menu item
- Silent: cancel of the rename prompt. Line: `.debug` `rename cancelled`. Day file: no. Volume: per user action. P3.

**platform-engine-observing-state-32** | Engine+Observing.swift:104-111 | `observeNow`, `willSend`
- Silent today: the display count given to the observation and the size of the remembered id set. Line (events): `.debug` `observation of \(displays) displays at \(timeMs) ms; \(ids) window ids remembered`. Day file: no. Volume: per scan. P3.

## 4. Cross-cutting notes for the lead

- The slice has two persistence stories: day-file reach and error context. None of its bare-`Logger` categories (`runtime-state`, `bar-snapshot`, `variant-recovery`) reaches the files. Easiest fix without new categories: use the Engine's `eventLog` for these lines (every extension in this slice can call it). The alternative is to add categories to `EventLogRecord.Category` and the file's acceptance list.
- Add one shared helper, for example `Engine.logFailure(_ what: String, _ error: any Error, level: OSLogType = .error)`, that writes `what: type domain code` public and the description private. `Engine.log(_:_:to:)` (RuntimeState:138) and `reportMirrorProblem` (VariantRecovery:37) duplicate the idea today, and both omit `NSError.domain`.
- Add an edge-triggered helper (a small struct holding the last state, logging only on change plus every Nth repeat) for repeated failures: window list unreadable, write skipped while blocked, scan in flight. Without it a persistent failure at the 2 s tick would flood the 100 MB budget.
- Every silent `guard ... else { return }` in this slice follows the pattern "a decision that makes the event a no-op". A consistent text shape would help `koko log` greps: `<noun> <verb>: <reason>` (`foreground ignored pid 123: newer activation`).
- The `processed` line cannot say what an `activated` event was about (no pid, no window) and says only the number of effects. Adding pid and window to `activated`'s `kind` (EventLogLine.swift:113) and the effect kinds would remove many of the proposals above (11, 13, 15) but changes a format the e2e oracle parses (`processed` regex: the tail is `((?: \S+)*?) queued`, so extra words after the kind are accepted). Not verified against all oracle consumers.
- HUD announces: the day file keeps only `announce on <screen>`. Variant recovery's three announces (VariantRecovery:62, :69, :103) carry the user-facing explanation of a conflict; consider a public short code for HUD lines ("announce on X [variant-conflict]") so the file says what kind of message it was while the text stays private.
- Outside the slice but met here: Engine+Launch.swift:33 `guard !mirrors.blocked else { return }` and :34-37 (trust lost during launch), :60-65 (launch retry loop on an unreadable window list) are silent; Engine+Settings.swift:189-193 drops `failure.code`; Engine.swift:417-419 is the silent drop of gap 13; Engine.swift:218 default `leftAtParkPoint` log is not persisted either.
- Test impact: the Engine takes `eventLog` as an init parameter with a default, so tests already run with `file: nil`; new lines are testable by injecting an `EventLog` with a file. None of the proposals touches KokoCore (ADR-0002 stays intact).

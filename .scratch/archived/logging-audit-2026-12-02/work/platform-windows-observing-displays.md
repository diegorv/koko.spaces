# Logging audit: platform-windows-observing-displays

Slice: Sources/KokoPlatform/{WindowSystem, Observing, Displays, Coordinates, Apps/AppDisplayName}.

Headline: **the slice has zero log calls.** No `Logger`, no `EventLog`, no `import os` in any of the 12 files. Every failure, fallback and drop in it is invisible. Its decisions only show through the Engine's per-event `events` line (`displays changed|same`, effect COUNT) and, for a thrown effect, `EffectDispatcher.carryOut` (category `effects`, `.error`, bare Logger, so never in the day files).

Conventions used below (SW-28): public = ids, pids, window ids (CG numbers), display keys, counts, error type and code, durations, booleans. Private = bundle ids, app names, titles, frames, points, `\(error)`.
"Day file" = would go through `EventLog` (`events` category) at `.notice` or above. `LiveWindowSystem`, `LiveObservationTriggers`, `LiveDisplayProvider` and `WindowListReader` hold no `EventLog` today; the lead must inject one (or a small shared `PlatformLog` wrapper). New `events` lines must not begin with `#<n> `, `hotkey `, `url `, `announce on` or `dropped park of window`, which e2e/src/oracles/events.ts parses; anything else parses as `other` and is safe.

## 1. Files read (every line)

| File | Lines |
|---|---|
| Sources/KokoPlatform/WindowSystem/AppAnswer+Reading.swift | 13 |
| Sources/KokoPlatform/WindowSystem/LiveWindowSystem.swift | 194 |
| Sources/KokoPlatform/WindowSystem/WindowListReader.swift | 51 |
| Sources/KokoPlatform/WindowSystem/WindowScan.swift | 53 |
| Sources/KokoPlatform/WindowSystem/WindowScanError.swift | 5 |
| Sources/KokoPlatform/WindowSystem/WindowSystem.swift | 54 |
| Sources/KokoPlatform/Observing/LiveObservationTriggers.swift | 120 |
| Sources/KokoPlatform/Displays/DisplayProvider.swift | 9 |
| Sources/KokoPlatform/Displays/LiveDisplayProvider.swift | 66 |
| Sources/KokoPlatform/Displays/PanelPlacement.swift | 71 |
| Sources/KokoPlatform/Coordinates/CoordinateFlip.swift | 17 |
| Sources/KokoPlatform/Apps/AppDisplayName.swift | 30 |
| Total | 683 |

For context I also read (not in the slice, not audited): Engine/Engine+Observing.swift, the `carryOut`/`movePointer` part of Engine/EffectDispatcher.swift, Engine/EventLogLine.swift, EventLogFile/EventLog.swift, Accessibility/AccessibilityError.swift, the notification list of Accessibility/AccessibilityWatcher.swift.

## 2. Existing logs

| file:line | category | level | public | private | day file? | problem |
|---|---|---|---|---|---|---|
| (none) | | | | | | The slice contains no log call. |

Related logs outside the slice that cover part of the slice's behavior (for the lead, not counted):
- Engine/Engine+Observing.swift:82-89: the nil observation (window list unreadable) is dropped with only a comment, no line.
- Engine/EffectDispatcher.swift:~290 (`carryOut` catch): logs a thrown `setPosition/restore/park/focus` as `.error` in category `effects` with type and code public. Bare Logger, so it never reaches the day file and it is gone after ~16 h on a busy Mac. A `park` that returns nil (EffectDispatcher:256) is dropped silently.
- Engine/EffectDispatcher.swift:227-233: `movePointer` logs `skipped` or `movePointer` whether or not `CGWarpMouseCursorPosition` succeeded.
- `EventLogLine.processed` says `displays changed`, never which displays, and never which effects.

## 3. Gaps, ordered by priority

Level words: `.notice` = `OSLogType.default` (persists in unified log; reaches the day file only through `EventLog(.events)`).
Dedup note: several P1 failures repeat on every scan while the condition lasts (scans run on every AX notification, and AX move/resize notifications map to `.windowsChanged`, so a window drag produces many scans). Log them on transition (first failure, then recovery), not per scan. The lead needs a tiny "log on change" helper (see section 4).

### P1

**platform-windows-observing-displays-01** | WindowListReader.swift:12-13, 19-21; LiveWindowSystem.swift:30, 76-77 | `WindowListReader.entries()`, `entries(fromAnswer:)`, `LiveWindowSystem.observe`, `windowIDs()`
- Silent today: `CGWindowListCopyWindowInfo` returning nil, or something that is not `[[String: Any]]`, gives nil. `observe` returns nil, the Engine drops the scan (Engine+Observing.swift:82-89, only a comment) and resets `observedWindowIDs` to `[]`. `windowIDs()` nil on the 2 s tick is also dropped silently (Engine+Observing.swift:152).
- Undiagnosable bug: "I switched workspaces, nothing parked, and `koko state` is stale for minutes." The events file shows no `observed` line at all and no reason; unified log shows nothing.
- Proposed line: category `observing`, `.error`, first failure only: `window list unreadable: <nil|not a window list> (observation dropped)`; on recovery `.notice`: `window list readable again after <n> failed reads`. Distinguish nil from wrong type in `entries(fromAnswer:)`.
- Private: none.
- Day file: yes. Volume: rare; up to every 2 s while failing, so log on transition only.

**platform-windows-observing-displays-02** | AppAnswer+Reading.swift:10; WindowScan.swift:35-51; LiveWindowSystem.swift:38-58 | `AppAnswer.init(reading:)`, `WindowScan.answer(to:within:)`, `LiveWindowSystem.observe`
- Silent today: when an app's read throws (`AccessibilityError.cannotComplete`, `.failed(code:)`, anything else) or the 3 s deadline wins, the reason is thrown away: `case .failure: self = .notAnswering`. The core then keeps the app's windows as they were. Nobody learns which app, which error, or whether it was the timeout.
- Undiagnosable bug: "Terminal windows did not park/restore on a switch" or "a new window of app X never became tracked": was the app hung, did AX return `-25204` (cannotComplete), `-25211` (apiDisabled), or was the 3 s deadline too short for a many-window app? `WindowScan.answerTimeout` carries the comment "Not yet checked against many-window apps on a real Mac" and there is no data to check it with.
- Proposed line: category `observing`, `.notice`, on transition into not answering: `app pid <pid> not answering: <timeout after <ms> ms | <ErrorType> <code>>`; on transition back `.notice`: `app pid <pid> answering again`. Private: `\(error)` and bundle id (`bundle <id>`). Needs the reason carried out of `WindowScan` (return `(AppAnswer, WindowScanError/Error?)` or log in the `Read` closure built at LiveWindowSystem:44, which knows the pid, and in the timeout branch of WindowScan via a pid/label parameter). Per-pid previous state kept in `LiveWindowSystem`.
- CAUTION when implementing: WindowScan.swift:45-46 turns a cancelled sleep into `.failure(.timedOut)`. When a newer scan cancels this one (Engine+Observing.swift:73), every read ends in `CancellationError`/"timedOut" at once and the observation is discarded. Check `Task.isCancelled` (or `error is CancellationError`) and do not log those as app failures, or every superseded scan logs a false "not answering" for every app.
- Day file: yes. Volume: rare (transitions only); without dedup, a hung app logs every scan.

**platform-windows-observing-displays-03** | WindowListReader.swift:33-43 | `entries(from:)`
- Silent today: `compactMap` drops any CG window entry missing id, owner pid, layer or bounds (and any whose `kCGWindowNumber` is not `UInt32`, etc.). A dropped entry is a window that does not exist for the core: tracked windows read as closed.
- Undiagnosable bug: "a window vanished from koko's state while still on screen" with no trace that CoreGraphics listed it in an unexpected shape (an OS update changing a key type would drop every window with zero log).
- Proposed line: category `observing`, `.error`, only when dropped > 0 and the count changed since last time: `window list: dropped <d> of <n> entries (missing <id|pid|layer|bounds> counts: ...)`. Private: none (counts only).
- Day file: yes. Volume: rare; dedup by (dropped, total) change.

**platform-windows-observing-displays-04** | LiveWindowSystem.swift:163-167 | `focusedWindow(of:answers:)`
- Silent today: `try? await worker.focusedWindowID()` swallows the error; the nil is treated "alike" as no frontmost app / no focused window (doc comment, lines 154-156). The `guard` at 164 also returns nil with no trace when the frontmost app did not answer.
- Undiagnosable bug: "I clicked another app and koko did not follow the focus (zone / workspace stays on the old window)". The observation carries `frontmostWindow = nil` and the following `activated(focusedWindow: nil)` matches no tracked window. Cannot tell whether the read failed (AX error code), the app was not answering, or the app really has no focused window.
- Proposed line: category `observing`, `.notice` when the read throws: `frontmost window read failed pid <pid>: <ErrorType> <code>`; `.debug` for each guard branch: `frontmost window not read: <no frontmost app | app pid <pid> not answering | no worker>`. Private: `\(error)`.
- Day file: yes for the throw case. Volume: rare; the `.debug` branches per scan.

**platform-windows-observing-displays-05** | LiveWindowSystem.swift:92-94 (callee `AccessibilityWorker.park`, consumer EffectDispatcher.swift:256-258) | `park(_:at:)`
- Silent today: `park` returns nil when the read-back of the window's top-left fails, and returns the actual top-left otherwise. A nil makes the dispatcher skip `parkLanded` silently, so the core never learns where the window ended up. A non-nil position different from the target (macOS refused the y, ADR-0003) is never named either; only the core's later `shown but seen at its park point` line hints at the result.
- Undiagnosable bug: "a hidden workspace's window is still visible after a switch" or "window keeps re-parking": cannot tell whether the park AX call failed, was clamped by macOS, or the read-back failed.
- Proposed line: category `effects`, `.notice` when nil: `park window <windowID> pid <pid>: position not read back`; `.notice` when read-back differs from the target by more than 1 pt: `park window <windowID> pid <pid>: landed away from target (dx <n>, dy <n>)` (deltas only, in whole points); `.debug` when equal: `park window <windowID> landed at target in <ms> ms`. Private: target and landed points.
- Day file: yes for the nil and the differs cases. Volume: one per window parked (tens per switch), so only the two anomalies at `.notice`.

**platform-windows-observing-displays-06** | LiveWindowSystem.swift:88-90, 176-182 | `restore(_:to:)`, `displayFrames`
- Silent today: `CGGetActiveDisplayList` failing (either call, lines 178 and 180) returns `[]`, which is passed to `worker.restore(... displays:)`. With no display frames the restore cannot clamp or pick a display; the failure and the empty list are never recorded. The `prefix(Int(count))` also hides a count mismatch between the two calls.
- Undiagnosable bug: "a window restored off screen / at the wrong place after a display change". No line says that the display list used for the restore was empty or which `CGError` came back.
- Proposed line: category `effects`, `.error`: `restore window <windowID>: CGGetActiveDisplayList failed (CGError <code>), restoring with no display frames`. Also `.debug`: `restore window <windowID> with <n> display frames`. Private: none; frames stay private if ever logged.
- Day file: yes for the failure. Volume: rare.

**platform-windows-observing-displays-07** | LiveWindowSystem.swift:113-116 | `warpPointer(to:)`
- Silent today: `CGWarpMouseCursorPosition` and `CGAssociateMouseAndMouseCursorPosition` both return a `CGError` that is ignored; the dispatcher then logs `movePointer` as if it worked.
- Undiagnosable bug: "pointer follows display did not move the pointer" (a core setting): the events file shows `movePointer` with no failure and nothing says the warp returned an error.
- Proposed line: category `effects`, `.error`, only when either call is not `.success`: `pointer warp failed: warp CGError <code>, associate CGError <code>`. Private: the target point (a window centre tells a frame).
- Day file: yes. Volume: rare.

**platform-windows-observing-displays-08** | LiveDisplayProvider.swift:43, 60-64 | `identifiedScreens()`, `uuid(of:)`
- Silent today: a screen with no `NSScreenNumber` or whose `CGDisplayCreateUUIDFromDisplayID` returns nil is "left out" (comment line 42): koko behaves as if that monitor is not connected, so its workspace is parked/ treated as disconnected, with no trace. Also feeds `PanelPlacement` (PanelPlacement.swift:67).
- Undiagnosable bug: "my second monitor is ignored by koko / its workspace moved to the main display": nothing says AppKit listed a screen koko dropped.
- Proposed line: category `displays`, `.error`, on change of the count only: `screen left out: <no NSScreenNumber | no CoreGraphics UUID> (<k> of <n> screens identified)`. Private: the screen's `localizedName`.
- Day file: yes. Volume: rare; `currentDisplays()` runs per observation, so dedup on (k, n) change.

**platform-windows-observing-displays-09** | LiveDisplayProvider.swift:17, 38-40 | `currentDisplays()`, `identifiedScreens()`
- Silent today: `NSScreen.screens` empty (seen during sleep, lid close with no external, reconfiguration) returns `[]`, so the core observes a world with zero displays.
- Undiagnosable bug: "after waking the Mac all workspaces were reshuffled / windows vanished". An observation with `displays: []` and the workspaces parked on missing displays is indistinguishable from a normal one in the events file (`displays changed` only).
- Proposed line: category `displays`, `.error`: `AppKit reports no screens, observing with no displays`; recovery `.notice`: `screens back: <n>`.
- Day file: yes. Volume: rare; dedup on transition.

**platform-windows-observing-displays-10** | LiveObservationTriggers.swift:65-67 (plus LiveDisplayProvider.swift:16-25) | didChangeScreenParameters trigger, `currentDisplays()`
- Silent today: a display reconfiguration only yields `.scan`. The Engine's line says `displays changed`, never which displays, their main/built-in roles, or the new count. The day file cannot tell what the display set was before or after a hot-plug, a mirror toggle or a resolution change.
- Undiagnosable bug: "after I unplugged the monitor, workspace 3 landed on the wrong display": no record of which display keys existed at the time, which was main, or whether the id suffix (`DisplayID.identify` index for same-UUID displays) changed.
- Proposed line: category `displays`, `.notice`, at the screen-parameters notification and at the first observation: `screen parameters changed: <n> displays [<key>:main|builtin, ...]`; at `.debug` also, per observation, nothing. Private: names and frames (`<key> "<name>" <frame>` as the private part).
- Day file: yes. Volume: rare (hot-plug, sleep/wake, resolution change; wake can emit a burst, tolerable).

**platform-windows-observing-displays-11** | WindowListReader.swift:26-29 | `onScreenEntries()`
- Silent today: `CGWindowListCopyWindowInfo(.optionOnScreenOnly)` nil becomes `[]` via `?? []`; the pointer service then finds no window under a mouse-down and ignores the drag. Called on mouse-down and on each frame of a drag (PointerService:175, 203).
- Undiagnosable bug: "dragging a window does nothing" or "pointer follow / drag-to-zone stops reacting": nothing shows that the list was unreadable.
- Proposed line: category `pointer`, `.error`, on transition only (never per frame): `on-screen window list unreadable`; recovery `.notice`: `on-screen window list readable again`. Never log the success path above `.debug` (per-mouse-move path).
- Day file: yes. Volume: rare, as long as it is edge-triggered.

**platform-windows-observing-displays-12** | LiveWindowSystem.swift:55, 184-193 | `processStart(of:)`
- Silent today: `sysctl(KERN_PROC_PID)` failure returns 0 as the process start (comment: "the process has just ended"). The value is part of an app's identity in `ObservedApp`; a 0 for a live app (any errno other than the process having just ended) makes its identity differ from earlier observations.
- Undiagnosable bug: "all windows of app X were treated as a new app after a scan and their seats/rules were lost". With no errno the cause (sysctl EPERM/ENOMEM vs a race) cannot be known.
- Proposed line: category `observing`, `.error` when errno is not ESRCH: `processStart sysctl failed pid <pid> errno <n>`; `.debug` for ESRCH: `pid <pid> ended before its start time was read`.
- Day file: yes for the error case. Volume: rare; per app per scan if it persists, so dedup per pid.

### P2

**platform-windows-observing-displays-13** | LiveWindowSystem.swift:84-98 | `setPosition`, `restore`, `park`, `focus`
- Silent today: success of each window call is untraced, and so is its duration (an AX call may take the whole messaging timeout, SW-6). The Engine line counts effects but never says which ran or how long. A throw is logged elsewhere (EffectDispatcher `carryOut`, bare Logger).
- Undiagnosable bug: "switching takes 3 seconds" or "the switch paused": no data on which app's AX call was slow, nor in which order calls ran.
- Proposed line: category `effects`, `.debug`: `<op> window <windowID> pid <pid> ok in <ms> ms`; `.notice` when the call takes over 1 s: `<op> window <windowID> pid <pid> slow: <ms> ms`. Private: target frame/point.
- Day file: only the slow `.notice`. Volume: per effect (tens per switch), `.debug`.

**platform-windows-observing-displays-14** | LiveWindowSystem.swift:24-68 | `observe(displays:time:)`
- Silent today: nothing records what an observation contained or how long it took: CG entries, apps asked, apps not answering, apps skipped (koko's own pid, non-regular), whether the session was locked, whether the left mouse was down, destroyed ids carried.
- Undiagnosable bug: "a scan fed the core a world with 0 apps / only half the apps": there is no way to tell whether the apps were missing from `NSWorkspace`, filtered, or timed out.
- Proposed line: category `observing`, `.debug` per scan: `observed windows <n> apps <a> notAnswering <k> destroyed <d> locked <bool> mouseDown <bool> in <ms> ms`; `.notice` when `ms` > 1000 or `notAnswering` > 0 changes. Private: none.
- Day file: only the `.notice` case. Volume: per scan; can be several per second during a window drag, so `.debug` only.

**platform-windows-observing-displays-15** | WindowScan.swift:21-51 | `answers(to:within:)`
- Silent today: how long each app took to answer, and how close it came to the 3 s deadline, is not recorded. The tuning comment (lines 8-13) says it was never checked on a real Mac.
- Undiagnosable bug: "app X is intermittently marked not answering": was it always near 3 s or a one-off hang?
- Proposed line: category `observing`, `.debug` per app: `app pid <pid> read <n> windows in <ms> ms`; `.notice` when `ms` > 1500 (half the deadline): `app pid <pid> slow read <ms> ms (deadline 3000)`. Private: bundle id.
- Day file: slow case yes. Volume: per app per scan at `.debug`; slow case rare. Needs a clock (`ContinuousClock`) around `read()` at WindowScan.swift:39 or in the closure at LiveWindowSystem:44.

**platform-windows-observing-displays-16** | LiveObservationTriggers.swift:35, 78-90; LiveWindowSystem.swift:120-132 | `start()`, `stop()`, `startWatching`, `stopWatching`
- Silent today: the service starts only while koko is trusted; start and stop (trust granted, revoked) leave no trace here, nor how many AX workers were attached, nor that the loop was cancelled.
- Undiagnosable bug: "after revoking and re-granting Accessibility, koko stopped reacting to window changes": was `stopWatching` called, how many workers had a handler on restart?
- Proposed line: category `observing`, `.notice`: `observation triggers started: <w> workers watching`; `triggers stopped`. Private: none.
- Day file: yes. Volume: rare.

**platform-windows-observing-displays-17** | LiveObservationTriggers.swift:46-68 | system triggers
- Silent today: which NSWorkspace/system signal asked for a scan is not recorded: launch, terminate, hide, unhide, wake, activate, screen parameters, screen locked.
- Undiagnosable bug: "windows reshuffled after wake" or "after the screen locked": the events file shows an `observed` line but not why.
- Proposed line: category `observing`, `.notice` for wake, screen locked and screen parameters (rare, state-changing): `trigger <wake|screenLocked|screenParameters>`; `.debug` for launch, terminate, hide, unhide, activate with pid: `trigger <kind> pid <pid>`. Private: app name / bundle id.
- Day file: yes for the `.notice` ones. Volume: rare for those three; launch/terminate a few per minute.
- Lead note: only `com.apple.screenIsLocked` is observed (line 93); no unlock signal exists, so the unlock is only caught by the 2 s window-id check, which scans only when ids differ. A log can show this; I did not verify a bug.

**platform-windows-observing-displays-18** | LiveWindowSystem.swift:169-172 | `isSessionLocked`
- Silent today: a nil session dictionary or missing key reads as "not locked"; the lock flag drives whether the core and `acceptForeground` ignore the observation (Engine+Observing.swift:30).
- Undiagnosable bug: "koko moved windows while the screen was locked" or "ignored my switch because it thought it was locked": no trace of which value was read or that the dictionary was nil.
- Proposed line: category `observing`, `.notice` on a change of the value: `session locked <true|false>`; `.error` once if the dictionary is nil: `CGSessionCopyCurrentDictionary returned nil, assuming unlocked`.
- Day file: yes. Volume: rare.

**platform-windows-observing-displays-19** | LiveObservationTriggers.swift:55-64, 60 | didActivateApplication handler
- Silent today: `guard let pid = app?.processIdentifier else { return }` drops an activation whose userInfo has no app; `self?.engine?` nil drops it too. No `appActivated` trigger, no `activated` event follows, so focus follow is lost silently.
- Undiagnosable bug: "activating app X did not make koko follow".
- Proposed line: category `observing`, `.notice`: `activation notification without an app, dropped`; `.debug`: `activation pid <pid> order <n>` (the notice order and `possibleFeedback`, already known to the Engine). Private: none.
- Day file: the dropped case yes. Volume: rare for the drop, per activation for the debug.

**platform-windows-observing-displays-20** | PanelPlacement.swift:35-36, 45, 54, 65-69 | `index(of:in:)`, `topLeft(of:size:on:)`
- Silent today: when the display named by the panel's model matches no screen, `?? 0` silently falls back to the first screen; with no screens it returns nil (the panel/prompt does not open or opens at no point) and screens without a UUID are skipped (line 37).
- Undiagnosable bug: "the build panel / name prompt opened on the wrong monitor" or "did not appear": nothing says which display was asked for or that the fallback was taken.
- Proposed line: category `displays`, `.notice`: `panel <buildPanel|namePrompt> for display <key> found no screen, using the first`; `.error`: `panel <name> not placed: no screens`. Needs `index(of:in:)` to say whether it matched (return `Int?` and apply the fallback in the caller). Private: none.
- Day file: yes. Volume: rare (user action).

**platform-windows-observing-displays-21** | LiveWindowSystem.swift:106-108 | `pointerLocation()`
- Silent today: `CGEvent(source: nil)?.location` nil returns nil; the dispatcher treats nil as "not on the display" and warps (EffectDispatcher:227-231), changing the outcome.
- Undiagnosable bug: "pointer jumped although it was already on the right display" (the `skipped` path was not taken).
- Proposed line: category `effects`, `.notice`: `pointer location unreadable, warping anyway`.
- Day file: yes. Volume: very rare.

### P3

**platform-windows-observing-displays-22** | LiveWindowSystem.swift:100-102 | `activateKoko()`
- Silent today: `NSApp.activate()` gives no answer and macOS may refuse (comment in WindowSystem.swift:41-44).
- Proposed line: category `effects`, `.debug`: `activateKoko requested, frontmost pid before <pid>`; optionally after the next scan `frontmost pid <pid>`. Private: none. Day file: no. Volume: per switch to an empty display.

**platform-windows-observing-displays-23** | LiveObservationTriggers.swift:69-75, 101-119 | AX notification trace
- Silent today: which AX notification (`windowsChanged`, `windowDestroyed`, `focusChanged`) from which pid caused which engine call (`requestScan`, `send(.activated)`, `requestScan(thenActivate:)`).
- Proposed line: category `observing`, `.debug`: `ax <windowsChanged|windowDestroyed <id>|focusChanged <id|none>> pid <pid>`. Private: none. Day file: no.
- Volume: HIGH. Moved and resized AX notifications map to `.windowsChanged` (AccessibilityWatcher.swift:25-30, 122), so a window drag emits many per second. `.debug` only; consider coalescing the line (count per scan) for the observed summary (gap 14).

**platform-windows-observing-displays-24** | LiveWindowSystem.swift:14, 46, 135-152 | worker lifecycle
- Silent today: a worker (one thread per app) is created for each new regular app or any pid given to `worker(for:)`, and released when the app is no longer in a scan (line 46 replaces `workers`), which stops its thread. `startWatching` of a fresh worker returns no sign of success.
- Proposed line: category `observing`, `.debug`: `worker created pid <pid> (watching <bool>)`; `worker released pid <pid>`. Private: none. Day file: no. Volume: per app launch/quit.

**platform-windows-observing-displays-25** | LiveWindowSystem.swift:31, 72-74 | `destroyedWindowIDs`
- Silent today: a window id is noted as destroyed and later pruned when CoreGraphics stops listing it; the core only sees the set.
- Proposed line: category `observing`, `.debug`: `window <id> noted destroyed`; `pruned <n> destroyed ids no longer listed`. Day file: no. Volume: per window closed.

**platform-windows-observing-displays-26** | LiveObservationTriggers.swift:42, 60, 104-118 | `engine?` nil paths
- Silent today: if the Engine is gone (shutdown) every trigger is dropped via optional chaining; also the loop's `self?` at line 42.
- Proposed line: category `observing`, `.debug`: `trigger <kind> dropped: engine gone`. Day file: no. Volume: shutdown only. Low value; skip if volume of work matters.

**platform-windows-observing-displays-27** | LiveObservationTriggers.swift:36 | `start()`
- Silent today: a second `start()` returns silently.
- Proposed line: category `observing`, `.debug`: `triggers already started`. Day file: no. Volume: rare.

**platform-windows-observing-displays-28** | AppDisplayName.swift:9-21, 24-29 | `of(_:)`, `icon(_:)`
- Silent today: nil when the app is not installed or has no display name; callers (bar snapshot, `koko state`, Settings) show a blank or a fallback.
- Proposed line: category `app`, `.debug`: `app name not resolved for bundle <id>` (bundle id private). Day file: no. Volume: per snapshot row; potentially high, so deduplicate or skip.

No gap: CoordinateFlip.swift (pure arithmetic), WindowScanError.swift, DisplayProvider.swift, WindowSystem.swift (protocol; its documented nil/throw cases are covered by gaps 01, 05, 21), `WindowListReader.isSameFrame`.

## 4. Cross-cutting notes for the lead

- The whole slice has no logger. Needs one `Logger` per category it writes (`observing`, `displays`, `effects`, `pointer`) plus an `EventLog` handed to `LiveWindowSystem`, `LiveObservationTriggers` and `LiveDisplayProvider` for the day-file lines. `WindowListReader`, `WindowScan` and `PanelPlacement` are static/pure enums used by tests; a static `Logger` is fine there.
- A "log on change" helper is needed by gaps 01, 02, 08, 09, 11, 12, 18: remember the last state per key (pid, or a name) and emit one line on entering failure and one on recovery. Without it, a persistent failure logs once per scan (many per second during drags).
- Carry reasons, not just outcomes: `AppAnswer.notAnswering` loses the error and the timeout (AppAnswer+Reading.swift:10). Return the reason alongside the answer from `WindowScan.answers` so the caller that knows the pid logs it. Beware that a cancelled scan produces `timedOut`/`CancellationError` for every app (WindowScan.swift:44-47); filter on `Task.isCancelled`.
- The only per-window outcome lines today are failures in `EffectDispatcher.carryOut` (bare Logger, never in the day file). Consider routing that line through `EventLog(.events)` at `.error`, and adding effect kind and window id to a success line; the Engine line counts effects only.
- Any line on the AX notification path (gap 23) or `onScreenWindowList` success path is per-mouse-move/per-drag-frame: `.debug` at most.
- `displays changed` in the Engine's line is a bare boolean; gap 10 and a snapshot of display keys on change in the Engine would close the main blind spot for multi-display bugs (owner has not hand-tested multi-display, per memory).
- New `events` lines must avoid the prefixes the e2e oracle parses (`#<n> `, `hotkey `, `url `, `announce on`, `dropped park of window`); other text parses as `other`.
- Not verified: I did not run koko or check whether `LiveSystemNotificationCenter` or `AccessibilityWorker` log (out of slice). The claim that AX moved/resized notifications cause one scan each is from the notification list and mapping in AccessibilityWatcher.swift, not measured.

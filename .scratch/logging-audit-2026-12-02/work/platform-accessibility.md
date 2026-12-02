# Logging audit: platform-accessibility

Slice: `Sources/KokoPlatform/Accessibility/*`, `Sources/CKokoPrivate/*`. Read-only audit; no source edited.

## 1. Files read

| File | Lines |
|---|---|
| Sources/KokoPlatform/Accessibility/AccessibilityElement.swift | 188 |
| Sources/KokoPlatform/Accessibility/AccessibilityError.swift | 13 |
| Sources/KokoPlatform/Accessibility/AccessibilityPlan.swift | 63 |
| Sources/KokoPlatform/Accessibility/AccessibilityStep.swift | 13 |
| Sources/KokoPlatform/Accessibility/AccessibilityWatcher.swift | 137 |
| Sources/KokoPlatform/Accessibility/AccessibilityWorker+Windows.swift | 74 |
| Sources/KokoPlatform/Accessibility/AccessibilityWorker.swift | 171 |
| Sources/CKokoPrivate/CKokoPrivate.c | 1 (one comment line, no code) |
| Sources/CKokoPrivate/include/CKokoPrivate.h | 12 (declares `_AXUIElementGetWindow` only) |

Also read for context (outside the slice, not audited): `WindowSystem/LiveWindowSystem.swift`, `WindowSystem/WindowScan.swift`, `WindowSystem/AppAnswer+Reading.swift`, `Engine/EffectDispatcher.swift` (carryOut, lines 249-292), `Debug/DebugProbes.swift`, `EventLogFile/EventLog.swift`.

## 2. Existing logs

**There is no log call of any kind in this slice.** No `Logger`, no `os` import, no `EventLog`. Every error either becomes a thrown `AccessibilityError` or is dropped.

The only place an AX failure is ever logged is one level up, outside the slice:

| file:line | category | level | public part | private part | reaches day file? | problem |
|---|---|---|---|---|---|---|
| Engine/EffectDispatcher.swift:287 (context) | `effects` (bare Logger) | .error | `effect not carried out: <kind> of window N (<bundle id>): <ErrorType> <code>` | `\(error)` | no (bare Logger, not EventLog; unified log only, about 16 h) | The `<code>` is `(error as NSError).code`. For `AccessibilityError` that is the Swift enum case index, not the AX code. Measured with a swiftc test: `.failed(code: -25205)` gives 0, `.cannotComplete` gives 1, and `CancellationError` also gives 1. The real AX code is only in the `.private` part, which the store redacts. So the AX code is nowhere in any persisted log. Also the failing step is unknown, a cancelled effect looks the same as a timeout, and the bundle id is in the public part (SW-28 calls bundle ids private). See gap -02. |

Slice-internal count: 0 logs, 0 problems.

## 3. Gaps, by priority

Conventions: new category `accessibility` (SW-28, one per area), `Logger(subsystem: "dev.diegorv.koko-spaces", category: "accessibility")`. A Logger is Sendable, so it is safe on the worker threads. "Day file" answers need the lead's decision: `EventLog` only accepts `events` and `socket`, so these lines reach the day files only if `EventLogRecord.Category` gains `accessibility` (or the lines are routed through an `EventLog` instance). `pid` is public (an id); app names and bundle ids are not available in this slice. After the fact a pid cannot be mapped back to an app, so the lead should decide on a worker-created line (gap -21) that pairs pid with bundle id. AX error codes are numbers and are public. Frames, positions and titles go in the private part.

AX code reference for the helper (-25200 failure, -25201 illegalArgument, -25202 invalidUIElement, -25203 invalidUIElementObserver, -25204 cannotComplete, -25205 attributeUnsupported, -25206 actionUnsupported, -25207 notificationUnsupported, -25208 notImplemented, -25209 notificationAlreadyRegistered, -25210 notificationNotRegistered, -25211 apiDisabled, -25212 noValue, -25213 parameterizedAttributeUnsupported, -25214 notEnoughPrecision).

### P1

**platform-accessibility-01** | AccessibilityElement.swift:72-84 and 106-129 | `perform(_ steps:onWindow:inApp:pid:)` and private `perform(_ step:...)`
- Silent today: every step runs even after a failure, and only the first failure is thrown (`firstFailure ?? error`). A second or third failed step is dropped. The thrown error carries the AX code but not which step failed. If the last step `setEnhancedUserInterface(true)` fails, the app's flag stays off with no trace.
- Undiagnosable bug: "after a switch the window stayed at the old size / did not move". The effects line says only `restore of window N failed: AccessibilityError 0`. You cannot tell whether setSize, the first setPosition or the second setSize failed, nor whether later steps succeeded.
- Proposed line (in the `catch` at line 79, one per failed step): category `accessibility`, `.error`, `ax step failed: pid=\(pid) window=\(windowID) step=\(stepName) ax=\(axCode)(\(axName))`. Private: `target=\(value)` (size or point). `windowID` comes from `windowID(of: window)`, an extra IPC call, acceptable only on the failure path.
- Needs a `logName` on `AccessibilityStep` (`setEUI(false)`, `setSize`, `setPosition`, `raise`, `activateApp`).
- Day file: yes. Volume: rare; at most one line per failed step, a hung app produces up to 5 per effect.

**platform-accessibility-02** | AccessibilityError.swift:4-12 (with EffectDispatcher.swift:285-289) | `AccessibilityError`
- Silent today: the AX code is lost on its way to the log (see section 2). Code 0 stands for every `.failed`, and code 1 stands for both `.cannotComplete` and `CancellationError`.
- Undiagnosable bug: any "effect not carried out" in the log. You cannot tell "app hung" (timeout) from "app refused" (-25200) from "permission revoked" (-25211) from "window gone" (-25202) from "effect cancelled by stop()".
- Proposed fix (not a log line): make `AccessibilityError` conform to `CustomNSError` with `errorCode` = AX raw value (`cannotComplete` = -25204), and give it a `description` such as `cannotComplete(-25204)`. In the effects line, print the error description publicly (it holds only a number) and treat `CancellationError` separately, for example `.info "effect cancelled"`. Public text: `effect not carried out: \(summary): \(type) \(code)`, where code is now the AX code.
- Day file: yes, but `effects` is a bare Logger today, so it needs the EventLog route. Volume: per failed effect, rare.

**platform-accessibility-03** | AccessibilityElement.swift:121-126 | `perform(step)` case `.activateApp`
- Silent today: `NSRunningApplication(processIdentifier:)` nil (the app exited) and `running.activate()` returning false both throw a synthetic `.failure` (-25200), the same code as a real AX failure.
- Undiagnosable bug: "the hotkey raised the window but the app did not come to the front, or the keyboard stayed in the old app". The raise succeeded and activation failed, and nothing says so.
- Proposed lines: `.error` `activateApp failed: pid=\(pid) reason=no-running-application`; `.error` `activateApp failed: pid=\(pid) reason=activate-returned-false frontmostPid=\(NSWorkspace.shared.frontmostApplication?.processIdentifier ?? -1)`. No private part. Optional `.debug` on success: `activateApp ok: pid=\(pid)`.
- Day file: yes. Volume: per focus effect on failure only.

**platform-accessibility-04** | AccessibilityElement.swift:54-61 | `window(_:inApp:)`
- Silent today: throws `invalidUIElement` when the app lists no window with the id, and `.failure` when the attribute is not an array. Which one happened, how many windows the app listed, and what ids they had are all lost. Every restore, park and focus passes through here.
- Undiagnosable bug: "park or restore of window N does nothing for app X". Possible causes: the window closed, it is on another macOS Space and not listed, its `_AXUIElementGetWindow` id changed, or the app is Electron and exposes ids differently. Today it is one line, `AccessibilityError 0`.
- Proposed lines: `.error` `ax window not listed: pid=\(pid) window=\(windowID) listed=\(windows.count) ids=\(ids.prefix(20))` (ids are numbers; only the cause is needed); on read failure `.error` `ax windows read failed: pid=\(pid) window=\(windowID) ax=\(code)`. pid is not a parameter of `window(_:inApp:)` today, so add it or log at the callers in AccessibilityWorker+Windows.swift:51, 63 and in `perform(_:onWindow: windowID...)` at line 46.
- Day file: yes. Volume: rare (per failed effect).

**platform-accessibility-05** | AccessibilityElement.swift:21-24 (and 25-35); AccessibilityWorker+Windows.swift:11-17; WindowSystem/AppAnswer+Reading.swift:10 (context) | `windowCandidates`
- Silent today: a failed window-list read or any failed window attribute (any of 6 reads per window; the first `cannotComplete` aborts the whole compactMap) throws. `WindowScan.answer` then turns every error, and the 3 s timeout, into `.notAnswering` and drops the error. The reason (timeout vs AX code vs cancelled by deadline) and which app is never logged. The same app can be "not answering" every scan and nobody knows.
- Undiagnosable bug: "windows of app X are not tracked / not parked after a switch / the bar shows too few windows", because that app's scan reported `notAnswering`. Today there is no way to see it happened, how often, or whether it is a hung app or the Accessibility permission (-25211).
- Proposed lines: in the worker's `windowCandidates` (`do/catch` around line 12, rethrow after logging): on first failure after success, `.error` `ax scan failed: pid=\(pid) ax=\(code) took=\(ms)ms` (state: a `lastScanFailed` Bool on the worker, only touched on its thread); repeated failures `.debug`; on recovery `.notice` `ax scan recovered: pid=\(pid)`. Inside `attribute()` (line 152) and `isSettable` (line 167) on throw: `.error` `ax attribute timed out: pid=\(pid) window=\(windowID) attr=\(name)` (attr names are constants, public). The scan timeout itself lives in `WindowScan.answer` (outside the slice, another auditor): one `.notice` `ax scan timed out after 3s: pid=\(pid)`.
- Day file: yes for the transition lines. Volume: per scan per failing app; transition logging keeps it to a few lines per hang.

**platform-accessibility-06** | AccessibilityElement.swift:142-145 (callers 27, 59, 136); AccessibilityWatcher.swift:66-67, 103-107, 126-129 | `windowID(of:)` (two copies)
- Silent today: the `AXError` of `_AXUIElementGetWindow` is thrown away and mapped to 0. The callers then skip the window silently (`guard windowID != 0 else { continue }` in watchWindows, `id == 0 ? nil : id` in focusedWindowID, `layers[0]` nil in windowCandidates, `handler(.focusChanged(windowID: nil))`). The header (CKokoPrivate.h:7-9) says this private call may disappear on a future macOS; nothing would show it.
- Undiagnosable bug: after a macOS update (or for one app) every window of the app vanishes from koko, because the private id call fails. It looks the same as "no windows". Also an element for which the call fails is never watched, so its destroyed/moved notifications are lost.
- Proposed line: `.error` `ax window id unreadable: pid=\(pid) ax=\(code) context=\(scan|focus|watch|lookup)`, rate-limited with a one-shot per-process flag per code (an `Atomic<Bool>` or per worker): the first occurrence `.fault` `private AX window id API failing: ax=\(code)`, later ones `.debug`. Windows without a window id are normal for some elements, so a `.debug` per occurrence is right; the `.fault` is for the first.
- Day file: yes for the first (fault/error). Volume: usually 0; if the API breaks, once per window per scan, hence the rate limit.

**platform-accessibility-07** | AccessibilityElement.swift:25-28 | `windowCandidates` compactMap `guard let layer = layers[windowID], let frame = try frame(of: window) else { return nil }`
- Silent today: a window is silently left out of the candidates for three different reasons: no id (0), id not in the CoreGraphics list (closing, or on another Space or off-list), no readable frame (position/size missing or wrong AXValue type).
- Undiagnosable bug: "window W of app X is never managed / never parked". It can be a window koko deliberately treats as closing or a frame that failed to read; there is no record which.
- Proposed line: `.debug` per dropped window: `ax window dropped: pid=\(pid) window=\(windowID) reason=\(no-id|no-cg-layer|no-frame)`; plus a `.notice` once per scan only if `no-frame` happened for a window that did have a layer (that is unexpected): `ax window has no frame: pid=\(pid) window=\(windowID)`. No private part.
- Day file: the `.notice` yes. Volume: `.debug` per closing window per scan; `.notice` rare.

**platform-accessibility-08** | AccessibilityElement.swift:87-91, 95-97, 101-104, 149-154, 160-175 | `topLeft(of:)`, `attribute()`, `bool()`, `isSettable()`, `value()`
- Silent today: every AX error other than `cannotComplete` is mapped to nil or false. That includes `apiDisabled` (-25211, Accessibility permission revoked), `invalidUIElement` (window died mid-read), `notImplemented`, `illegalArgument`. Consequences hidden: `isPositionSettable` becomes false, `isMinimized` / `AXFullScreen` read as false, `isEnhancedUserInterfaceOn` reads as off (so the animation toggle is skipped), role/subrole/title read as nil. The decision "this window is not movable" therefore rests on a swallowed error.
- Undiagnosable bug: "window W is never parked because koko thinks its position is not settable", or "an app animates when parked because its EUI flag read as off by an error". Also after a permission reset, every read returns nil with `apiDisabled`.
- Proposed line: in `attribute()` and `isSettable()` only, for unexpected codes (everything except success, `noValue` -25212, `attributeUnsupported` -25205): `.info` `ax read refused: pid=\(pid)? attr=\(name) ax=\(code)`. For `apiDisabled` specifically `.fault` `ax api disabled: Accessibility permission missing ax=-25211` (one-shot per process). pid is not a parameter here, so thread it through or log from the worker.
- Day file: `.fault` yes; the `.info` no. Volume: `.info` could repeat per attribute per window per scan if an app misbehaves, so keep it `.info`, not `.notice`.

**platform-accessibility-09** | AccessibilityElement.swift:131-138; AccessibilityWorker+Windows.swift:71-73; WindowSystem/LiveWindowSystem.swift:166 (context `try?`) | `focusedWindowID(ofApp:)`
- Silent today: returns nil for three different reasons (attribute error that is not a timeout, value not an `AXUIElement`, id 0) and throws on timeout, which the caller then drops with `try?`. The core treats all as "no focused window".
- Undiagnosable bug: "focus tracking says no focused window / the active-window change was ignored for app X". You cannot tell whether the app has none, the read timed out, or the id is unreadable.
- Proposed line: `.debug` `ax focused window: pid=\(pid) result=\(id|none-no-value|none-wrong-type|none-id-zero)`; on thrown timeout `.info` `ax focused window read timed out: pid=\(pid)`.
- Day file: no (per scan of the frontmost app; verbose). Volume: once per observation.

**platform-accessibility-10** | AccessibilityPlan.swift:58-62 and AccessibilityWorker+Windows.swift:61-67 | `AccessibilityPlan.focus(isMinimized:)` returning `[]`
- Silent today: a focus effect on a minimized window does nothing at all, by design (comment in the plan), but it is an early return that drops work and leaves no trace.
- Undiagnosable bug: "I focused window W with a hotkey / koko arrangement and nothing happened". The effect is reported as carried out (no throw).
- Proposed line (in `focus(window:)` after reading `isMinimized`): `.notice` `ax focus skipped, window minimized: pid=\(pid) window=\(windowID)`. No private part.
- Day file: yes. Volume: per focus of a minimized window, rare.

**platform-accessibility-11** | AccessibilityWatcher.swift:41-44; AccessibilityWorker.swift:48-52 | `AccessibilityWatcher.init?` and `startWatching`
- Silent today: `AXObserverCreate` failing returns nil from the init; `startWatching` then stores nil and returns. No trace, and nothing retries (the next `startWatching` call only comes from a new worker or a new `LiveObservationTriggers.start`). The app is then never watched: no created, destroyed, moved, minimized or focus notifications.
- Undiagnosable bug: "windows opened or closed in app X are only noticed on an unrelated later scan" or "focus changes of app X are ignored".
- Proposed line: `.error` `ax observer create failed: pid=\(pid) ax=\(code)`. The init returns nil and drops the code, so log inside the init before `return nil` (the code is the return of `AXObserverCreate`). Also `.error` for a nil `created` with success.
- Day file: yes. Volume: rare, per app launch.

**platform-accessibility-12** | AccessibilityWatcher.swift:50-52 and 87-92 | `init` app notifications, `watch(_:)` window notifications
- Silent today: the `AXError` of every `AXObserverAddNotification` is ignored: `cannotComplete` (app not ready, common at launch, which AeroSpace treats specially), `notificationUnsupported`, `invalidUIElement`, `notificationAlreadyRegistered`. A failed registration means that notification is never delivered for that window or app.
- Undiagnosable bug: "window destroyed/moved/minimized notifications for app X do not arrive", so the core relies on later scans only; "a closed window stays in the bar until the next scan".
- Proposed line: for each failure, `.error` `ax notification not added: pid=\(pid) window=\(windowID or app) name=\(name) ax=\(code)`. Names are AX constants, public. `notificationAlreadyRegistered` is expected on a re-watch, so downgrade it to `.debug`.
- Day file: yes. Volume: rare; a failing app gives up to 3 + 5 per window lines once.

**platform-accessibility-13** | AccessibilityWorker.swift:69-84 (74-76, 81-83, 132-142, 148-162) | `run(_:)`, `ContinuationSlot`
- Silent today: (a) a call cancelled before its turn returns at line 75 (`guard slot.isWaiting else { return }`) and never runs: the work is dropped with no trace. (b) A call cancelled while it is running (or while the thread is stuck in an earlier call) resumes with `CancellationError` at once while the body may still run to the end on the thread: a restore or park can still execute after the dispatcher stopped it. (c) Several calls queue behind a thread that is hung in AX for the 1 s messaging timeout per call, with no trace of the queue.
- Undiagnosable bug: "a park never happened, the window stayed on screen after the switch" (dropped before its turn behind a hung call), or "the window moved late, after I had switched again" (ran after cancellation). Both are invisible today.
- Proposed lines (`run` needs a `label: String` such as `windowCandidates`, `restore`, `park`, `focus`, `setPosition`, `focusedWindowID`): `.notice` `ax call dropped before running: pid=\(pid) op=\(label) waited=\(ms)ms`; `.notice` `ax call cancelled while queued or running: pid=\(pid) op=\(label)` (log from `cancel()` when the state was `.waiting`; the body-still-running case is detected when the thread reaches line 78 and `isWaiting` is false after the body, so log `ax call finished after cancel: pid op ran=ms`).
- Day file: yes (these explain lost work). Volume: rare; on stop() the dispatcher cancels all in-flight calls, so a burst of lines at shutdown is expected.

**platform-accessibility-14** | AccessibilityWorker+Windows.swift:22-58 with AccessibilityPlan.swift:20-35 | `setPosition`, `park`, `restore`, plan choice
- Silent today: nothing records which plan ran. `restore` chooses between `[size, position, size]` and the cross-display `[position, size, position, size]`; when `current` is nil (read failed, `try?` at line 52) or either frame is on no display the plan silently falls back to the same-display order. The EUI flag state decides whether 2 more steps run. `park` reads back the top-left (line 40) and returns nil if that read fails; the dispatcher decides whether macOS "refused y" from it, but the read-back value is never shown.
- Undiagnosable bug: "after a move to the other display the window kept the old display's size" (was the cross-display order used? was `current` nil? was `displays` empty from `LiveWindowSystem.displayFrames` failing?), and "the window parked at y N but should be at y M" (was the reported top-left different, or the read nil?).
- Proposed lines: after the call, one summary per window effect, `.notice`: `ax restore: pid=\(pid) window=\(windowID) plan=\(same-display|cross-display) eui=\(on|off) currentKnown=\(true|false) displays=\(displays.count) ok took=\(ms)ms`; private: `from=\(current) to=\(frame)`. For park: `ax park: pid=\(pid) window=\(windowID) eui=\(on|off) landed=\(exact|offset|unreadable) took=\(ms)ms`; private: `asked=\(position) reported=\(topLeft)`. For setPosition `.debug`. Failed ones are covered by gaps -01 and -04; this line is for the success path and the decision.
- Day file: yes (public part). Volume: one line per window effect, i.e. per window moved in a switch (typically 2-20 per switch); about the same as the Engine's own event line count, acceptable.

### P2

**platform-accessibility-15** | AccessibilityElement.swift:114, 117 | `perform(step)` `AXValueCreate` nil
- Silent today: a nil `AXValueCreate` (non-finite size or point) throws a synthetic `.failure`, indistinguishable from a real AX failure.
- Undiagnosable bug: a restore with a NaN or infinite frame from the core would show as an ordinary AX failure.
- Proposed line: `.fault` `ax value not created: pid=\(pid) step=\(setSize|setPosition)`; private: `value=\(size or point)`.
- Day file: yes. Volume: never in a healthy run.

**platform-accessibility-16** | AccessibilityWatcher.swift:59-63 | `watchWindows()`
- Silent today: if the window list read fails or is not an array, the function returns, leaving the watched set stale: new windows are not watched, closed ones are not unwatched.
- Undiagnosable bug: "moved/minimized notifications for a new window of app X do not arrive".
- Proposed line: `.info` `ax watch refresh failed: pid=\(pid) ax=\(code)`. (It is only called after a successful candidate read, so it is rare.)
- Day file: no. Volume: rare.

**platform-accessibility-17** | AccessibilityWatcher.swift:78-85, 94-98, and AccessibilityWorker.swift:38-44 | `stop()`, `unwatch`, `deinit`
- Silent today: the `AXError` of `AXObserverRemoveNotification` is ignored. SW-37 (line 48) says the observer holds `self` unretained and `stop()` must remove every registration before the owner lets go; a failed removal of a live registration (anything other than `notificationNotRegistered` / `invalidUIElement`) would leave a dangling refcon and a later crash in the callback.
- Undiagnosable bug: a rare crash in `AccessibilityWatcher.callback` after an app's worker is released. Today nothing shows a removal failed.
- Proposed line: `.error` `ax notification not removed: pid=\(pid) target=\(app|window) name=\(name) ax=\(code)` except for expected dead-element codes (`.debug`).
- Day file: yes for `.error`. Volume: rare.

**platform-accessibility-18** | AccessibilityWatcher.swift:112-120 | `received` destroyed-notification fallback
- Silent today: a destroyed notification for an element that is not among the watched ones (for example `watchWindows` already pruned it on a scan) is turned into `.windowsChanged`, which loses the "this window was destroyed" fact the core uses (`windowDestroyed`). Also the created branch (105-111) hands over `.windowsChanged` even when the id is 0 and the window is not watched.
- Undiagnosable bug: "window W closed but koko kept it as a ghost / handled it as hidden for a while".
- Proposed line: `.notice` `ax destroyed element not among watched windows: pid=\(pid) watched=\(windows.count)`; `.notice` `ax window created without id: pid=\(pid)`.
- Day file: yes. Volume: per window close at worst, low.

**platform-accessibility-19** | AccessibilityWorker.swift:69-84 (74-78, 85) | `run(_:)` timing
- Silent today: no timing of any AX call. A call that sat in the queue or ran for seconds (up to 1 s per attribute) leaves no number anywhere; hung apps are only visible as `notAnswering`.
- Undiagnosable bug: "the switch felt slow / effects arrived late"; "which app is slow".
- Proposed line (the `label` from gap -13): `.notice` `ax call slow: pid=\(pid) op=\(label) queued=\(ms)ms ran=\(ms)ms` when queued+ran exceeds 250 ms, otherwise `.debug`. Timestamps taken at enqueue (before line 74) and around line 78 with `ContinuousClock`.
- Day file: yes for slow ones. Volume: slow ones rare; `.debug` per call otherwise.

**platform-accessibility-20** | AccessibilityElement.swift:26, 62; AccessibilityWatcher.swift:46, 88; AccessibilityWorker.swift:77 | `AXUIElementSetMessagingTimeout`
- Silent today: the returned `AXError` is ignored. SW-6 relies on the 1 s timeout; if the set fails the call uses the default (a long system timeout), and a hung app would block its thread far longer than the scan deadline.
- Undiagnosable bug: "app X's thread stays stuck for many seconds, though the messaging timeout is 1 s".
- Proposed line: `.error` `ax messaging timeout not set: pid=\(pid) ax=\(code)`. Public only.
- Day file: yes. Volume: never in a healthy run.

**platform-accessibility-21** | AccessibilityWorker.swift:26-44, 48-61 | `init`, `deinit`, `startWatching`, `stopWatching`
- Silent today: worker creation, release, watch start and stop have no line, and `startWatching` returns silently when already watching (line 50).
- Undiagnosable bug: "app X was never watched" or "when did koko stop watching app X". Combined with the pid-only logs of this slice, nothing says which app a pid was.
- Proposed lines: `.notice` `ax worker created: pid=\(pid)` with private `bundle=\(...)` from the caller (LiveWindowSystem.makeWorker; outside the slice, `NSRunningApplication` lookup is available there); `.notice` `ax worker released: pid=\(pid)`; `.notice` `ax watching started: pid=\(pid) windows=\(count)` after the watcher exists; `.notice` `ax watching stopped: pid=\(pid)`; `.debug` `ax startWatching ignored, already watching: pid=\(pid)`.
- Day file: yes for the notices. Volume: once per app lifetime (at most a few dozen at startup).

### P3

**platform-accessibility-22** | AccessibilityWatcher.swift:100-124, 132-136 | `received(_:from:)`, `callback`
- Silent today: no trace which notification arrived for which window (`kAXMovedNotification` and `kAXResizedNotification` all collapse to `.windowsChanged`).
- Undiagnosable bug: "why did a scan run now", "was the move notification delivered".
- Proposed line: `.debug` `ax notification: pid=\(pid) name=\(name) window=\(windowID or none)`. **Per-frame warning:** moved and resized fire continuously while a window is dragged, so never above `.debug` here, and consider logging only the names other than moved/resized, or the first of a burst.
- Day file: no. Volume: per notification, can be hundreds per second during a drag.

**platform-accessibility-23** | AccessibilityWatcher.swift:64-75, 87-98 | `watchWindows`, `watch`, `unwatch`
- Silent today: which windows are watched and when one stops being watched.
- Proposed line: `.debug` `ax watch window: pid=\(pid) window=\(windowID)` and `.debug` `ax unwatch window: pid=\(pid) window=\(windowID)`.
- Day file: no. Volume: per window open or close.

**platform-accessibility-24** | AccessibilityWorker+Windows.swift:11-17 | `windowCandidates`
- Silent today: no per-app scan summary.
- Proposed line: `.debug` `ax scan: pid=\(pid) listed=\(n) candidates=\(m) dropped=\(n-m) took=\(ms)ms`; private: nothing.
- Day file: no. Volume: per scan per app (dozens per scan).

**platform-accessibility-25** | AccessibilityWorker+Windows.swift:22-29 | `setPosition`
- Silent today: the debug probe's move has no trace beyond the HUD text.
- Proposed line: `.debug` `ax setPosition: pid=\(pid) window=\(windowID) eui=\(on|off)`.
- Day file: no. Volume: only from `koko debug` probes.

### Files with no gap

- `AccessibilityStep.swift`: a pure value type, no system call. It needs only a `logName` property for the lines above.
- `CKokoPrivate.c`: one comment line, no code.
- `CKokoPrivate.h`: one declaration of `_AXUIElementGetWindow`; the log for its failure is gap -06. A symbol that disappears fails at dyld load, before any code runs, so no log can be added there.
- `AccessibilityPlan.swift`: pure, no log allowed in the plan itself (the decisions are logged at the worker, gaps -10 and -14).

## 4. Cross-cutting notes for the lead

- **AX error codes are lost today in two ways**: the slice drops them at the throw site (`windowID(of:)`, `attribute()`, the `try?` calls), and the effects line prints `(error as NSError).code`, the enum case index (0 or 1), while the real code sits in a `.private` part. Fix both: a `CustomNSError` conformance on `AccessibilityError` (one-line change) and the origin lines above. Test claim checked with a swiftc script: `.failed(code:-25205)` -> 0, `.cannotComplete` -> 1, `CancellationError` -> 1.
- **One helper for the slice**: `AccessibilityLog` with the shared `Logger`, `func name(_ code: AXError) -> String` (table above), `AccessibilityStep.logName`, and a `Duration` to ms formatter. Everything above is two or three lines per site.
- **The slice has no pid and no op label inside the pure-looking functions**. Gaps -01, -04, -05, -08 need the `pid` threaded into `AccessibilityElement` (a parameter, as `perform` already has) and `run` needs an `op` label. This is the main cost of adding the lines.
- **Day file**: `accessibility` must be added to `EventLogRecord.Category` (or the lines routed through an `EventLog`) for any of this to survive more than 16 hours; the `effects` category has the same problem today, and its failure line is the single most useful line for "a window did not move".
- **Bundle ids**: `EffectDispatcher.failureSummary` puts the bundle id in the public part, contrary to SW-28's wording. Either the rule or that line should change; the answer decides whether the pid-to-app mapping in gap -21 can be public.
- **Rate limits**: failures in this slice repeat per scan (a hung app fails every scan). Use state-transition logging (first failure / recovery) at `.error`/`.notice` and `.debug` for repeats; the worker thread owns that state, so it needs no lock.
- **Per-frame paths**: only the AX notification callback (`received`, gap -22) is high-rate (moved/resized during a drag); keep it at `.debug`.
- **Not verified**: I did not run koko or check the real AX codes returned by apps; the codes quoted are from the SDK constants. Gap priorities assume the effects line (EffectDispatcher:287) stays as a context line; other auditors own `WindowScan`, `LiveWindowSystem` and `EffectDispatcher`, so overlaps (the scan timeout line, the effects line) should be settled by the lead.

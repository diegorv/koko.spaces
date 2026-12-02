# 15: Accessibility, window-list and display failures name their step, attribute, pid and error code in the day file

**Status:** needs-triage
**Blocked by:** 05, 06

**What to build:** Every Accessibility call, window-list read and display read that fails or drops data today (a bare thrown AXError, a `try?`, a `compactMap`, an ignored return value) writes a line that names the step, the attribute, the pid and the AX or CoreGraphics code. An app that stops answering, and an unreadable window list, write one line when the state changes and one when it recovers, not one per scan. The rows marked `.debug` go to the debug tier of Issue 06.

Source: logging audit 2026-12-02 ([report](../report.md), section 8, Issue 15)
Decisions: D1 (decided by the owner: the private part reaches the day file in a separate `private` field, printed only with `koko log --private`); D2 (decided by the owner: `.info`/`.debug` rows go to the `debug-*.jsonl` tier); D4 (recommended, open at triage: new prefix-free lines in `events`, the `processed` line untouched); D8 (recommended, open at triage: a process-wide sink for the Live* services that are not injected)

## Problem and evidence

Paths: `P/` is `Sources/KokoPlatform/`. The Accessibility layer, the window-list reader and the display provider have no log calls at all (report section 1), so a failure leaves nothing: the worker throws a bare `AXError`, the callers turn it into a `.failure` or a nil, and the Engine counts effects. Lines are in category `events` at `.notice` unless the row says otherwise. `R` means Issue 05 routes the call site first. Bundle ids and titles stay in the `private` field.

Accessibility layer:

| ID | Where | Silent today | Proposed line | Level, file, volume |
|---|---|---|---|---|
| P1-72 | `P/Accessibility/AccessibilityElement.swift:72-84`, `:106-129` | A failed step throws a bare AXError, so the step and the attribute are lost; a failing `activateApp` becomes `.failure` | `ax <restore/park/focus> window <k> step <setPosition/setSize/raise/activateApp> AXError <c>` | `.error`, R, per failure |
| P1-73 | `AccessibilityElement.swift:54-61` | A window missing from the app's AX list throws `invalidUIElement`, like a dead element | `ax window <wid> not listed by pid <p> (<n> windows)` | R, rare |
| P1-74 | `P/Accessibility/AccessibilityWorker+Windows.swift:11-17`; `P/WindowSystem/WindowScan.swift:35-51`; `P/WindowSystem/AppAnswer+Reading.swift:10`; `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:191` | An app that times out or errors becomes `notAnswering` and its windows freeze, unlogged; a cancelled scan reports `timedOut` | on transition: `app pid <p> not answering (<timeout/AXError <c>/cancelled>)` and `app pid <p> answering again` | R, per transition |
| P1-75 | `AccessibilityElement.swift:25-28`, `:142-145`; `P/Accessibility/AccessibilityWatcher.swift:66-67`, `:103-107`, `:126-129` | Windows with id 0, no layer or no frame are dropped by `compactMap` | `scan pid <p> dropped <n> windows: id0 <a> noLayer <b> noFrame <c>`, when n is above 0 | R, per scan with drops |
| P1-76 | `AccessibilityElement.swift:87-104`, `:149-175` | Non-timeout errors become nil, `apiDisabled` included | `ax read <attribute> pid <p> AXError <c>`, once per (pid, code) | R, rare |
| P1-77 | `AccessibilityElement.swift:131-138`; `P/WindowSystem/LiveWindowSystem.swift:163-167` | The focused window: none, id 0 and an error look the same (`try?`) | `focused window pid <p> unread: <none/id0/AXError <c>>` | `.debug` for none and id0, notice for the error; per scan |
| P1-78 | `P/Accessibility/AccessibilityPlan.swift:58-62` | A focus on a minimized window has no steps and "succeeds" | `focus of window <k> skipped: minimized` | Y, rare |
| P1-79 | `P/Accessibility/AccessibilityWatcher.swift:41-52`, `:86-92`; `P/Accessibility/AccessibilityWorker.swift:46-53` | `AXObserverCreate` failing gives no watcher; the results of `AXObserverAddNotification` (`:51`, `:90`) are ignored | `ax observer pid <p> <not created AXError <c>/notification <name> not added AXError <c>>`, the first failure per app | R, rare |
| P1-80 | `AccessibilityWorker.swift:69-84` (not opened by the audit) | Calls cancelled when a worker ends are not marked | `ax call cancelled pid <p> <op>` | `.debug` |
| P1-81 | `AccessibilityWorker+Windows.swift:22-58`; `AccessibilityPlan.swift:20-35` (not opened by the audit) | Which plan (steps) ran for each effect is not recorded | `ax plan window <k> <steps>` | `.debug`, per effect |
| P2-24 | `AccessibilityElement.swift` (`AXValueCreate`, `:114`, `:117`) | A value that is not created skips the write | `ax value not created <attribute>` | R, rare |
| P2-25 | `AccessibilityWorker` `watchWindows` registration (`AccessibilityWatcher.swift:59-63`) | Window watch registration | trace | `.debug`, per scan |
| P2-26 | `AccessibilityWatcher.swift` stop and `unwatch` (`:78-85`, `:94-98`) | The results of `AXObserverRemoveNotification` are ignored (SW-37 crash risk) | `ax observer remove failed AXError <c>` | `.error`, R, rare |
| P2-27 | `AccessibilityWatcher.swift` destroyed-notification fallback (`:112-120`) | The fallback path is unmarked | trace | `.debug`, rare |
| P2-28 | `AccessibilityElement.swift:26`; `AccessibilityWatcher.swift:46` | The result of `AXUIElementSetMessagingTimeout` is ignored | a line on error, once per pid | R, rare |

The registration gap in P1-79 is the one `.scratch/late-first-window/issues/01-a-running-apps-first-window-is-not-tracked.md` describes: the result of each `AXObserverAddNotification` is dropped, `watchWindows` marks a window watched even when `watch` failed (`AccessibilityWatcher.swift:68-69`, `:74`), and `AccessibilityWorker.startWatching` (`:50`) does nothing once a watcher exists, so a failed registration is never retried. This Issue only writes the first registration failure per app with its AXError code. The retry, counting `kAXErrorNotificationAlreadyRegistered` as success, and adding a window to the watched set only after its registrations succeed stay in late-first-window Issue 01, which stays open. The line from this Issue is what shows whether that Issue's lead (registration failing for a long-idle app) is real.

Window list and displays:

| ID | Where | Silent today | Proposed line | Level, file, volume |
|---|---|---|---|---|
| P1-82 | `P/WindowSystem/WindowListReader.swift:12-21`; `LiveWindowSystem.swift:30`; `P/Engine/Engine+Observing.swift:82-89`, `:150-156` | An unreadable window list drops the scan; the 2 s check skips a tick (nil, or a scan in flight) | `window list unreadable (<scan/check>)`, once per transition, and a line when it reads again | R, rare |
| P1-83 | `WindowListReader.swift:24-43`; `P/Pointer/PointerService.swift:172-183` | Entries missing id, owner, layer or bounds are skipped; the on-screen list falls back to `[]`, so a mouse-down sees no window | `window list skipped <n> entries`; `on-screen window list unreadable` | R, rare |
| P1-84 | `LiveWindowSystem.swift:88-90`, `:176-182` | `CGGetActiveDisplayList` failing gives no display frames for a restore | `display list unreadable CGError <e>` | R, rare |
| P1-85 | `P/Displays/LiveDisplayProvider.swift:15-46`, `:60-64` | A screen with no UUID is left out; no screens gives `[]` | `display without UUID ignored (<n> screens)`; `no screens` | R, rare |
| P1-86 | `P/Observing/LiveObservationTriggers.swift:62-68` | A reconfiguration triggers a scan with no record of which displays came or went | `displays <n> [<key> main/built-in ...] configuration <id>` on every change; display names private | Y, rare |
| P1-87 | `LiveWindowSystem.swift:184-193`; `Sources/KokoCore/Workspace/WorkspaceState+WaitingPlaces.swift:66-70` | A sysctl failure gives process start 0, which the core reads as "process gone" | `process start unread pid <p>` | R, rare |
| P1-88 | `Engine+Observing.swift:29-42` | A foreground notice is dropped by one of seven guards (the report's count) in `acceptForeground`; the reason enum has one case per guard condition | `foreground pid <p> ignored: <reason>` | `.debug`; notice when the window is not shown; per app switch |
| P1-89 | `Engine+Observing.swift:76-80`, `:128-135` | Scans cancelled by a revocation or a newer request vanish | `scan cancelled: <revoked/superseded>` | `.debug`, per scan |
| P2-06 | `Engine+Observing.swift:154-157`; `LiveObservationTriggers.swift` | Why a scan ran | `scan <n> by <timer +a -b/activation/screen/wake/lock>` | `.debug`, per scan |
| P2-07 | `Engine+Observing.swift:22-25`, `:68-72`, `:93-98` | The activation pid is substituted, or an earlier request is overwritten | `scan activation pid <p> <substituted/superseded>` | `.debug`, per app switch |
| P2-08 | `Engine+Observing.swift:79-92`; `LiveWindowSystem.swift`; `WindowScan.swift` | Scan duration, per-app timing, apps that did not answer | `scan <n> took <ms> apps <a> notAnswering <k> slowest pid <p> <ms>` | `.debug`; notice over 1 s; per scan |
| P2-29 | `LiveWindowSystem.swift:169-172` | `isSessionLocked` falls back to false | `session lock unreadable` | R, rare |
| P2-30 | `LiveObservationTriggers.swift:55-64` (the guard at `:60`) | An activation notification with no running app is dropped, and no `activated` event follows | `activation without app pid <p>` | R, rare |
| P2-31 | `P/Displays/PanelPlacement.swift:35-69` | `?? 0` places a panel on the first screen | `panel placed on first screen: <reason>` | R, rare |

Multi-display status. The owner has not hand-tested more than one display for these behaviors, and no real two-screen trace of any line exists.
- Untested on two displays: P1-84, P1-85, P1-86 (the report says so explicitly: the line is proposed without a two-screen trace), P2-31.
- Independent of the display count: every other row.

## Acceptance criteria

- [ ] Each row above writes its line at the level the table gives. Each failure line names its step, attribute, pid and the AX or CoreGraphics code; none of the failures in the rows stays silent.
- [ ] `notAnswering` (P1-74) and window-list failures (P1-82) write one line when the state changes and one when it recovers, not one per scan. P1-76 writes once per (pid, code); P1-79 and P2-28 write once per app.
- [ ] P1-79 writes the first registration failure per app with the notification name and the AXError code. It changes nothing else: no retry, no change to the watched set. late-first-window Issue 01 keeps both and stays open.
- [ ] Rows marked `.debug` (P1-77 for none and id0, P1-80, P1-81, P1-88, P1-89, P2-06, P2-07, P2-08 under 1 s, P2-25, P2-27) go to the debug tier and not to `events`.
- [ ] No new line starts with `#<digits> `, `hotkey `, `url `, `announce on` or `dropped park of window`, and none is appended to a `processed` line. The oracle fixture test shows each new `events` line parses as `other`.
- [ ] Tests, written first and seen failing: fakes for the AX element and for the window list that fail each way (each AXError case of a step, a timeout, a cancelled call, an unreadable list, entries with a missing field), asserting the line read back through the recording sink of Issue 03 and, for the transition rows, that a second identical failure writes nothing.
E2E: quick

## Comments

- 2026-12-02: Filed from the logging audit at 62443f28. Line numbers are at that commit. Not reproduced live.
- 2026-12-02: Re-checked at 62443f28: `Sources/` is unchanged since the audit's 1af3eea8 and every cited range exists. `AccessibilityWorker.swift:69-84`, `AccessibilityPlan.swift:20-35` and `AccessibilityWorker+Windows.swift:22-58` were not opened by the audit (report section 9, pax-13 and pax-14). The register-failure lines of P1-79 are at `AccessibilityWatcher.swift:51` and `:90`; the late-first-window Issue cites them as `:50-52` and `:89-91`. No E2E scenario can make an app refuse an AX registration, so the E2E line shows only that the new lines do not disturb the oracle. In P2-30 the pid is not known when the notification carries no app, so the text from the report needs a rewrite; triage picks it.
- 2026-12-02: P1-74's transition line moved to Issue 24, the MVP cut ([ranking](../work/mvp-ranking/ranking.md)), on the Engine side and without a reason. `AppAnswer.notAnswering` carries no reason, and a cancelled scan never reaches the Engine (`Engine+Observing.swift:75-80`), so the `cancelled` reason cannot occur there. The AX-side reasons and every other row stay here.

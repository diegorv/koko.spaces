# 01: The first window of an app that ran with no window when koko launched is not tracked

**What to build:** a window an app opens after koko's launch is tracked, also when that app was already running with no window at the launch.

Seen on the owner's Mac on 2026-12-02, koko 0.2.709-0354a05, two displays. The Claude desktop app (`com.anthropic.claudefordesktop`, Electron) ran since 01:33 with no window, and koko was relaunched at 05:21 with Claude still windowless. At about 05:23, `open -b com.anthropic.claudefordesktop` opened Claude's window, a standard window that agent-desktop reports as visible, focused and accessible, 1900 × 939 on the AW2724HF. It never showed up in `koko state`, not after 5 s and not after a minute, and koko logged no notice line for it. After a quit and relaunch of koko, `koko state` listed it at once, in workspace 2. Not known yet: whether it happens for any app or only for Electron ones, and whether a second window of the same app is tracked.

The live e2e start `morning` (`e2e/scenarios/fixtures.ts`, `appWindow`) fails on this with `could not build morning: no Claude window in koko state` when Claude runs with no window.

**Blocked by:** None (can start immediately)

**Status:** needs-triage

- [ ] Reproduce: an app that runs with no window across koko's launch opens a window; `koko state` lists it.
- [ ] A test, written first and seen failing, at the level where the gap is (core or Engine with fakes).

## Comments

- 2026-12-02: found while running preferred-display-switch Issue 01's live sign-off (e2e run 20261202-052041-828d12e).
- 2026-12-02, reproduction attempt, koko 0.2.709-0354a05, not reproduced: TextEdit (no window across koko's relaunch, then File > New), Activity Monitor (its window closed, koko relaunched, reopened) and Claude (its window closed with the Close button, koko relaunched, then `open -b com.anthropic.claudefordesktop`) each had the window in `koko state` within 4-5 s. Claude came back as the same window 3099, in workspace 4 by the owner's app rule. Not the same as the first time: there Claude had been windowless for about four hours before koko's launch; here for under a minute. A lead, not checked: `AccessibilityWatcher.init` ignores what `AXObserverAddNotification` returns, and `startWatching` does nothing once a watcher exists, so if the app did not answer when koko registered `kAXWindowCreatedNotification` (a long-idle app may be slow to answer), koko would never hear of its new windows, and would log nothing. When it happens again: keep koko running, save `koko log --last 200` and `koko state`, then relaunch koko.

- 2026-12-02, from bug audit 2026-12-02 (`.scratch/bug-audit-2026-12-02/README.md`): the engine, accessibility and concurrency areas each reached the lead above on their own. Confirmed by a second reading: `AccessibilityWatcher.swift:50-52` and `:89-91` drop the result of each `AXObserverAddNotification`, and `:68-69` marks a window watched even when its registration failed; `AccessibilityWorker.swift:50` (`guard watching.watcher == nil`) rules out a retry; the app element has the 1 s messaging timeout (`:46`). Caveats: whether registration really fails for a long-idle app is unchecked. `didActivateApplication` (`LiveObservationTriggers.swift:113`) requests a scan on `open -b`, so that scan would be expected to see the window; the registration gap alone does not explain why it did not. The 2 s check (`Engine+Observing.swift:154`) compares only CG window id sets, so a window that comes back with an id koko already listed (3099 here) starts no rescan of its own. Suggested direction: keep each registration's result, retry the missing app-level ones on the app's next successful read (counting `kAXErrorNotificationAlreadyRegistered` as success), add a window to the watched set only once its registrations succeed, and log the first failure per app.

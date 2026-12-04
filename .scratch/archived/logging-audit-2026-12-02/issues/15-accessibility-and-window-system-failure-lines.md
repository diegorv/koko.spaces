# 15: A failed window move or focus names where it broke, and a failed Accessibility registration is written

**Status:** resolved
**Blocked by:** none

**What to build:**
- **Where it failed.** The existing `effect not carried out:` line (`Sources/KokoPlatform/Engine/EffectDispatcher.swift:290`) names, in its public text, the point where the effect failed. That is one of:
  - a read before the step loop: the enhanced-UI flag (`AccessibilityWorker+Windows.swift:24, :36, :50`), the window lookup (`:51, :63`) or the minimized read (`:64`);
  - the failing step (`AccessibilityElement.swift:75-83, :106-129`);
  - `not listed by pid, <n> windows`, for `:59-61`.

  `logError` makes only the type and code public (`EventLog.swift:42-46`), so the dispatcher puts the point into the message. No new line.
- **Registration failures.** The first failed `AXObserverCreate` or `AXObserverAddNotification` of an app in a run writes `observer for pid <p> failed: <notification> <AXError code>`. It goes to category `observing`, at .error, with the bundle id private.
  - `kAXErrorNotificationAlreadyRegistered` is not a failure.
  - No retry, and no change to the watched set: `late-first-window` Issue 01 keeps those.
- **Dropped windows.** Per pid, the Accessibility side counts the listed windows it dropped, as id 0 or not listed by CoreGraphics, or as having no frame. It writes a line only when those counts change.
- **Plumbing.** One `EventLog` is injected along `LiveWindowSystem` -> `AccessibilityWorker` -> `AccessibilityWatcher`. That is the pattern of `LiveMouseTap` and `CarbonHotkeyRegistry` (`Sources/KokoSpaces/KokoSpacesApp.swift:56-60`).

Source: logging audit 2026-12-02 ([report](../report.md), section 8, Issue 15, rows P1-72, P1-73, P2-24, P1-79 and P1-75). Cut at triage on 2026-12-03 after the review of the remaining Issues ([review](../work/review-2026-12-03/review.md), Issue 15).
Decisions: D4, recommended and taken at triage: new lines with no oracle prefix. D8 dropped: the `EventLog` is injected, with no process-wide sink.

## Problem and evidence

- **The failing point is unknown today.** [validate-15-16](../work/mvp-ranking/validate-15-16.md) counted 38 Chrome `focus … AccessibilityError` failures in one morning (2 per e2e launch) and 6 love2d `restore -25200` failures. -25200 and -25202 can each mean several things.
- **Most failures happen before the steps.** Every park and restore first calls `isEnhancedUserInterfaceOn` and the window lookup, outside `perform(steps)`, and a focus reads `isMinimized`. A B1-style timeout in that first call would name no step, even if the error carried one.
- **"Not listed" is routine.** Apps leave windows on another Space, and background native tabs, out of their AX list. A focus of such a window throws the same `invalidUIElement` as a dead element (`AccessibilityElement.swift:59-61`).
- **B2 needs the registration line.** A failed per-window registration means no moved or resized notification. The 2 s check compares CoreGraphics id sets only (`Engine+Observing.swift:154`), so a window the first scan refused is never scanned again in time (Issue 13). Issue 13's unmanaged line and this line, read together, tell the two causes of B2 apart.
- **What the counts cannot see.** They count only windows the app lists in `kAXWindows` (`AccessibilityElement.swift:24-28`). A window the app leaves out entirely leaves no trace, so a zero count does not mean the window was a candidate.
- **Nothing logs here today.** At HEAD, no code under Accessibility, the window list or the displays logs anything.
- **Coordination with `slow-app-moves` Issue 01** (`ready-for-agent`). It retries timeouts on the same dispatcher failure path and keeps the `effect not carried out:` text unchanged. Whichever lands second keeps the other's change: the retry lines stay, and the final line names the failure point.

Lines:

```
effect not carried out: restore of window 7 (<bundle id>) at window lookup: AccessibilityError -25202
observer for pid 502 failed: AXWindowCreated -25204
pid 502 dropped windows: id0 or unlisted 1, no frame 0
```

The first keeps its category (`effects`) and its level. None starts with an oracle prefix.

Multiple displays:
- Every kept row is per app or per window, so none depends on the display count.
- One display-dependent case is left out and untested on two displays: `AccessibilityWorker+Windows.swift:52` swallows a timeout on the current-frame read with `try?`, which switches the restore plan to the same-display order (`AccessibilityPlan.swift:25-32`).

## Acceptance criteria

- [x] **The failing point:** each `effect not carried out` line names where the effect failed, in its public text. The points are: the enhanced-UI read, the window lookup, the minimized read, each step, and `not listed by pid, <n> windows`.
- [x] **Registration:**
  - an app's first registration failure in a run writes one line;
  - `kAXErrorNotificationAlreadyRegistered` writes none;
  - a later failure for the same app in the same run writes none.
- [x] **Dropped windows:** the per-pid counts are written when they change, not on every scan.
- [x] **No oracle prefix:** the new lines start with none of the oracle's prefixes, and the bundle id stays private.
- [x] **Tests, written first and seen failing.** There is no AX seam, so the tests cover the pure parts:
  - the step loop with an injected per-step call;
  - the failure-point text;
  - the once-per-app and on-change rules;
  - `e2e/src/oracles/events.test.ts`: fixtures for the new lines, parsed as `other`.

  The registration failure itself cannot be forced on a real app.

## Comments

- 2026-12-02: Filed from the logging audit at 62443f28. Line numbers are at that commit. Not reproduced live.
- 2026-12-02: Re-checked at 62443f28: `Sources/` is unchanged since the audit's 1af3eea8 and every cited range exists. `AccessibilityWorker.swift:69-84`, `AccessibilityPlan.swift:20-35` and `AccessibilityWorker+Windows.swift:22-58` were not opened by the audit (report section 9, pax-13 and pax-14). The register-failure lines of P1-79 are at `AccessibilityWatcher.swift:51` and `:90`; the late-first-window Issue cites them as `:50-52` and `:89-91`. No E2E scenario can make an app refuse an AX registration, so the E2E line shows only that the new lines do not disturb the oracle. In P2-30 the pid is not known when the notification carries no app, so the text from the report needs a rewrite; triage picks it.
- 2026-12-02: P1-74's transition line moved to Issue 24, the MVP cut ([ranking](../work/mvp-ranking/ranking.md)), on the Engine side and without a reason. `AppAnswer.notAnswering` carries no reason, and a cancelled scan never reaches the Engine (`Engine+Observing.swift:75-80`), so the `cancelled` reason cannot occur there. The AX-side reasons and every other row stay here.
- 2026-12-03: Triaged to `ready-for-agent` on the owner's choice, cut to P1-72, P1-73, P2-24, P1-79 and P1-75 after the review of the remaining Issues, at 4d1f67b2. Line numbers are at that commit. The blocks on 05 and 06 are gone. Cut, kept in the report (section 8, Issue 15): every `.debug` row (Issue 06 is `wontfix`); the display and window-list rows (P1-84, the UUID half of P1-85, P2-31); P1-80 (a cancelled effect already prints `CancellationError` since Issue 22); P1-81 (the plan depends on reads that are not in the file); P1-82 (an unreadable window list: near-zero odds, about 15 lines if ever wanted); P1-88 (koko discarding its own pending focus is silent; low value). Not taken: running Issue 24's not-answering transition on the launch observation too (`Engine.swift:638` runs it for `.observed` only).
- 2026-12-03: No `E2E:` line: no scenario can make an app refuse a registration or fail a step on demand.

- 2026-12-03, branch `issue/15-accessibility-and-window-system-failure-lines`: docs(scratch): discovery for the AX failure point and registration lines; feat: a failed window move or focus names where it failed; feat: once-per-app registration and on-change dropped-window lines; feat: write refused AX observer registrations and dropped windows; docs: the failure point and the observing lines; e2e fixtures parse them as other; docs(scratch): review of the AX failure point and registration lines; fix: keep an app's AX report lines across its workers while it runs; docs(scratch): re-review of the per-app AX report state. Deliver: Review round 1 (claude): APPROVED, with 1 minor finding and 1 nit. Fixed, finding 1 (minor): the once-per-app report state was kept per worker. An app whose activation policy changed from regular to accessory and back kept its pid but got a new worker, so it could write a second registration-failure line in the same run, and its dropped-window counts started again from zero. Now `LiveWindowSystem` keeps an `AppAccessibilityReports` for each running pid. This is a Mutex-guarded `AccessibilityReports`, added in Sources/KokoPlatform/Accessibility/AccessibilityReports.swift. `LiveWindowSystem` passes it to every worker it makes for that pid. When a pid is no longer running, its entry is dropped at the next observation, so a reused pid starts fresh. `WatcherSlot` now holds only the watcher. New test: `AccessibilityWorkerTests."a worker made again for an app keeps the app's lines, so a later refusal writes none"`. It failed first (it did not compile) and passes now. - not fixed (nit): `Sources/KokoPlatform/Accessibility/AccessibilityWatcher.swift:36-38`. The Issue's plumbing note says the `EventLog` goes into `AccessibilityWatcher`. Instead, the watcher gets a closure and the worker holds the log and the state. This is a sound choice, since the state outlives a stopped watcher, and it changes no line. It is noted here so deliver sees the deviation from the "What to build" text. These nits are not tracked further. Checks: typecheck plus lint pass. AccessibilityWorkerTests: 5/5 pass. AccessibilityReportsTests: 3/3 pass. Not checked: the shared state in LiveWindowSystem, including the pruning of pids that are no longer running, has no test of its own, because exercising it needs real apps. Tests: exit=0 at d8736fa5 (log /Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github.worktrees/test-logs/logging-audit-2026-12-02/15-deliver.log). Reviews: round 1: APPROVED (.scratch/logging-audit-2026-12-02/work/15/review.md, by claude); round 2: APPROVED (.scratch/logging-audit-2026-12-02/work/15/review-2.md, by claude). Left open: minor: Tests/KokoPlatformTests/AccessibilityWorkerTests.swift:78-91. The new test passes one shared AppAccessibilityReports to two workers by hand, so it still passes if LiveWindowSystem.makeWorker (Sources/KokoPlatform/WindowSystem/LiveWindowSystem.swift:155-158) stops reusing the per-pid entry or stops pruning pids that ended. Optional fix: move the keep-or-prune rule into a small pure type and test it there..

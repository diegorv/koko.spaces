# 11: The Engine launches apps in the background and times their windows

**What to build:** the platform half of launching (spec, "Launching is a pure planner in the core..."; E17 option C, so the Engine never moves a launched window itself). A new seam carries out the `launch` effect (Issue 04), and the Engine owns the give-up, settle and re-check timers (Issue 10) on the injected clock.

- **The seam.** `AppLauncher` (SW-15), a protocol with one call: launch the app with this bundle id without activating it; it returns once the launch call has finished, or throws. No pid comes back: the claim learns it from an observation (D5, Issue 10). `LiveAppLauncher` resolves the app with `NSWorkspace.shared.urlForApplication(withBundleIdentifier:)` (as `appName` does, Sources/KokoSpaces/KokoSpacesApp.swift:99), throws when there is none, and calls `openApplication(at:configuration:)` with `activates = false`. `FakeAppLauncher` records each launch, can hold one until a test releases it, and can make one throw. The composition root wires the live one (KokoSpacesApp.swift:54-62); the Engine's init takes it as an optional parameter defaulting to none, with which every launch throws, so the existing test helpers do not change.
- **Taking the effects.** After its event's runtime state is written (Engine.swift:236, ADR-0005), the Engine takes `launch`, `awaitSettle` and `awaitRecheck` out of the batch and hands the rest to the dispatcher (:237-246). The dispatcher's log-only cases from Issues 04 and 10 stay, for the exhaustive switch (SW-40).
- **The queue.** Launches run one at a time, in the order their effects came; a launch that arrives while another runs waits behind it and is never dropped (SW-12). A launch ends when its call returns, not when a window appears. One that throws is followed by `launchFailed(BundleID)` and a HUD message, "<app> could not be opened" (for example "Slack could not be opened"), shown with `hud.announce` outside any batch, like the grant tip (Engine+Trust.swift:24); the name comes from the Engine's `appName` (Engine.swift:44-45), and the bundle id stands in when there is none. The queue's task is stored and cancelled by the Engine (SW-11).
- **Timers**, each a `ScheduledCall` on the injected `Scheduler` (Sources/KokoPlatform/Scheduling/Scheduler.swift:4-12), stored and cancelled by the Engine (SW-11). The delays are tuning values (spec:37):
  - give-up: when a launch starts, `launchGaveUp(BundleID)` after 20 s. The reducer ignores it when the app has no claim left.
  - settle: on `awaitSettle(member)`, `launchedWindowSettled(member)` after 0.35 s.
  - re-check: on `awaitRecheck(member)`, after the same 0.35 s, a scan, then `launchFinished(member)` after the observation that scan sends. The pending re-checks are kept the way `activationAfterScan` is (Engine.swift:68-69; Engine+Observing.swift:17-33), so a newer scan request that cancels this scan still carries them.
- **Trust.** Launching runs only while koko is trusted, like the dispatcher (EffectDispatcher.swift:74-88). On a revocation (Engine+Trust.swift:26-31) the Engine drops the queued launches, cancels its timers and the pending re-checks, and sends `launchGaveUp` once for each app that has a claim in the state, so no claim stays alive (Issue 10 makes the give-up end a claim that has a window too). A `launch` effect that arrives while koko is not trusted is dropped the same way. A launch call already under way runs to its end; its window, if any, joins as a plain newcomer.
- **The `launch` logger (D3).** One line when a claim is made, one when its window is bound, and one when the give-up ends it, found by comparing the claims in the state before and after each event (the core logs nothing, SW-43), under category `launch` (SW-28), with the bundle id and the member id public. The lines go through an injected hook that defaults to the log line, as `leftAtParkPoint` does (Engine.swift:101-103, 111-126).
- **The timing log.** One log line per event with how long `handle` (Engine.swift:227) and `persist` (:236) took, through an injected hook that defaults to the log line, as the `launch` lines do. It measures koko's own step before a move, which mvp-01-hardening #06 did not.
- **Waiting for the window** needs nothing new: NSWorkspace's launch notification asks for a scan (Sources/KokoPlatform/Observing/LiveObservationTriggers.swift:46-53), the app's Accessibility observer asks for one when its windows change (:62-66), and the window-id check every 2 s is the polling fallback (Engine+Observing.swift:6, 70-90).

**Files:** Sources/KokoPlatform/AppLauncher/AppLauncher.swift, Sources/KokoPlatform/AppLauncher/LiveAppLauncher.swift, Sources/KokoPlatform/Engine/Engine.swift, Sources/KokoPlatform/Engine/Engine+AppLaunching.swift, Sources/KokoPlatform/Engine/Engine+Trust.swift, Sources/KokoPlatform/Engine/Engine+Observing.swift, Sources/KokoSpaces/KokoSpacesApp.swift, Tests/KokoPlatformTests/Support/FakeAppLauncher.swift, Tests/KokoPlatformTests/EngineAppLaunchTests.swift

**Files, in detail:**
- Sources/KokoPlatform/AppLauncher/AppLauncher.swift, Sources/KokoPlatform/AppLauncher/LiveAppLauncher.swift (new; not under `Launch/`, which holds koko's own single-instance check, nor in `Engine+Launch.swift`, koko's own launch)
- Sources/KokoPlatform/Engine/Engine.swift, Sources/KokoPlatform/Engine/Engine+AppLaunching.swift (new), Sources/KokoPlatform/Engine/Engine+Trust.swift, Sources/KokoPlatform/Engine/Engine+Observing.swift
- Sources/KokoSpaces/KokoSpacesApp.swift
- Tests/KokoPlatformTests/Support/FakeAppLauncher.swift (new), Tests/KokoPlatformTests/EngineAppLaunchTests.swift (new)

**Blocked by:** 10

**Status:** ready-for-agent

**Notes:**

- `NSWorkspace.OpenConfiguration`, read in the macOS SDK header (AppKit `NSWorkspace.h`, `NSWorkspaceOpenConfiguration`) at Issue 04's triage: `activates` defaults to YES, so it must be set; `promptsUserIfNeeded` defaults to YES, and the completion handler waits until the user dismisses any such dialog, so a launch waiting on a dialog holds the queue; `createsNewApplicationInstance` defaults to NO, so a running app is reused.
- `activates = false` does not keep every app in the background: under `open -g`, Obsidian and a fresh Chrome window came to the front (mvp-01-hardening #06 Comments). Issue 10's hand-back (D5) answers that in the core. Whether koko's `.focus` can take the focus back from an app that activated itself under macOS's cooperative activation was not checked; release gate item 6 checks it by hand.
- Existing timers to follow: the window-id check (Engine+Observing.swift:70-74), the title write (Engine+RuntimeState.swift:43-46), the termination timeout (Engine.swift:92-93). `FakeScheduler.advance(by:)` runs every call that falls due, in order, including calls scheduled on the way (Tests/KokoPlatformTests/Support/FakeScheduler.swift:31-42). A scan cancelled by a revocation sends no `observed` (Engine+Observing.swift:58-68).
- The proposal for this part cancelled the timers on a revocation and sent `launchGaveUp` only for dropped launches. That left a claim whose window was bound waiting for a settle or a re-check that never came, and under D5 such a claim keeps its app's activations from switching anything. Hence the give-up for every app with a claim above.
- `RandomEngineRun` gives no launcher, so its launches throw and their claims end at once; its write-before-call check covers window-system calls only (Tests/KokoPlatformTests/Support/RandomEngineRun.swift:572-603). The write-before-launch order is pinned by the Engine test below.
- A real launch, its focus and the size of the jump are checked by hand (SW-24, release gate items 3 and 6); no criterion depends on them.
- **Test first**, with `FakeAppLauncher`, `FakeWindowSystem`, `FakeRuntimeStateFile` and `FakeScheduler`, events seen through `didHandle` (Engine.swift:97-100). Run the tests and see them fail before the change. Every existing test passes unchanged; if one must be edited, stop and report.

**Decided by the owner** (2026-11-20, Comments):

- **Q-T. The timing log is an acceptance line** (above), with one Engine test. The other way was judging the jump by eye only, at release gate item 6.
- **Q-X. A failed launch shows a HUD message** (above). Under reopen an uninstalled app shows it on every entry. The other way was saying nothing.
- **Issue 10's Q-S:** the settle stays, so the settle timer is built.
- **Triage picks, accepted by the owner:**
  - The timers' shape (Issue 10's pick): the reducer asks for each timer with an effect and the Engine sends an event back.
  - The give-up starts with the launch call, so a launch waiting in the queue has no give-up yet.
  - On a revocation, `launchGaveUp` for every app with a claim (Notes).
  - D3 names the category `launch`, which koko's single-instance check already uses (Sources/KokoPlatform/Launch/SingleInstance.swift:6); SW-28 asks for one category per area. Kept as D3 says; the other way was a category of its own, such as `app-launch`.

**Rules:** SW-7, SW-11, SW-12, SW-15, SW-16, SW-22, SW-27, SW-28, SW-40; ADR-0002, ADR-0005.

- [ ] Engine tests: a `launch` effect calls the fake launcher once, only after its event's runtime state is written; a launch that throws is followed by `launchFailed` for that app, and with no launcher given every launch is.
- [ ] An Engine test: a second launch while the first is held waits, runs once the first is released, and neither is dropped.
- [ ] Engine tests on the fake clock: `launchedWindowSettled` is sent at the settle delay and not before; on `awaitRecheck` a scan follows the delay and `launchFinished` follows that scan's `observed`, once, even when a newer scan request cancels that scan; with no window, `launchGaveUp` is sent 20 s after the launch started.
- [ ] An Engine test from end to end: under reopen, entering a workspace with a missing app launches it; a new window of that app in the next observation gets exactly one restore to the member's zone after the settle delay (the fake window system's calls), and none after the re-check when it stayed there.
- [ ] An Engine test: a revocation with a launch queued and a re-check pending calls the launcher no more, sends no scan, and sends `launchGaveUp` for each app with a claim; the state then holds no claim.
- [ ] An Engine test: the `launch` hook receives "made" and "bound" for a launch whose window is bound, and "made" and "given up" for one that shows no window.
- [ ] An Engine test: the timing hook receives one entry per event, with its `handle` and `persist` durations.
- [ ] An Engine test: a launch that throws shows "<app> could not be opened" on the fake HUD, with the bundle id for an app with no name, as well as sending `launchFailed`.
- [ ] The random runs keep passing.
- [ ] The typecheck check and the full suite pass.

## Comments

- 2026-11-19, triage: E17 is option C: the Engine launches and owns the settle, re-check and give-up timers; every move of a launched window is a reducer Effect (Issue 10).
- 2026-11-19, triage: split out of the old Issue 04 (D8): this Issue is the launcher seam, the queue, the timers and the logs.
- 2026-11-19, triage: plan Q2 (D3): a claim is transient, and the Engine gets a `launch` logger with lines for claim made, bound and given up.
- 2026-11-19, triage: self-activation (D5): the claim learns its app's pid from the observation, so the launcher returns none, and the claim lives until `launchFinished` or the give-up, which this Issue times.
- 2026-11-20, owner: Q-T (a), yes, a timing log around `handle` and `persist` is an acceptance line (an injected hook defaulting to the log line, plus one Engine test).
- 2026-11-20, owner: Q-X (b), a failed launch shows a HUD message such as "Slack could not be opened" (`hud.announce`, outside any batch).
- 2026-11-20, owner: the triage picks are accepted as written, including the `launch` log category.

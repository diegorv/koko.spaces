# 15 discovery: a failed move or focus names where it broke; a failed AX registration is written

No `spec.md` in the feature folder; the Issue and `README.md` hold the decisions. Lines at 41c9dbec. The e2e fixtures repeat `work/13` (literal lines copied from the Swift tests, parsed as `other`); here they come from new test files, not `EventLogLineTests`.

## Files that change

- New `Sources/KokoPlatform/Accessibility/AccessibilityFailure.swift`: `package struct AccessibilityFailure: Error` (`point`, `error: AccessibilityError`); `Point` = `enhancedUserInterfaceRead`, `windowLookup`, `notListed(windowCount:)`, `minimizedRead`, `step(AccessibilityStep)`, with `text` (`at enhanced UI read`, `at window lookup`, `at minimized read`, `at step set position`…, `not listed by pid, 3 windows`); the pure step loop `perform(_:with:)` (every step runs, first failure thrown at its step), lifted from `AccessibilityElement.swift:72-84`; `at(_:_:)` that names a read's point.
- `AccessibilityElement.swift`: `window(_:inApp:)` (`:54-64`) throws `.windowLookup` / `.notListed(n)`; the steps' `perform` (`:72-84`) calls the pure loop; `windowCandidates` (`:18-36`) also returns the dropped counts (id 0 or not in `layers`; no frame); `attribute`/`bool` and the two reads get typed throws.
- `AccessibilityWorker+Windows.swift:24, :36, :50, :64`: the enhanced-UI and minimized reads go through `at(_:_:)`; `windowCandidates` (`:11-18`) logs the dropped line when the counts change.
- New `AccessibilityReports` (same folder): per-app value with `registrationFailed(pid:notification:error:) -> String?` (first in the run, `notificationAlreadyRegistered` ignored) and `scanned(pid:dropped:) -> String?` (on change from the last, starting at 0/0). Kept in the worker's `WatcherSlot` (`AccessibilityWorker.swift:95-97`), so it outlives a watcher restarted by stop/start watching.
- `AccessibilityWatcher.swift:41-55, :87-92`: `AXObserverCreate` (named `create`: the lint fence keeps `AXObserver` out of the tests) and each `AXObserverAddNotification` result go to a failure closure the worker gives it; no retry, watched set unchanged.
- `AccessibilityWorker.swift`: `init(pid:eventLog: = EventLog(.observing))`; writes both lines at their level, bundle id private (`NSRunningApplication`, as the dispatcher).
- `LiveWindowSystem.swift:22, :147`: `init(eventLog: = EventLog(.observing))`, passed to each worker. `KokoSpacesApp.swift:44`: `LiveWindowSystem(eventLog: eventLog.with(.observing))`.
- `EffectDispatcher.swift:286-295`: an `AccessibilityFailure` adds ` <point text>` to the message and logs its `error`, so the type stays `AccessibilityError`.
- `DebugProbes.swift:129` catches `AccessibilityFailure` (setPosition now throws it); `WindowSystem.swift:26-28` doc; `FakeWindowSystem` `positionError` and a settable `failure` for the failing calls.
- Tests: new `AccessibilityFailureTests` (step loop, point texts, full line through a temp `EventLogFile`), new `AccessibilityReportsTests`; `EngineDispatchTests` (point reaches the effects record); `DebugProbesTests:149`.
- `e2e/src/fixtures/events.ts` + `e2e/src/oracles/events.test.ts`: the three lines parsed as `other`.
- Docs: `docs/spec/parking-and-rescue.md:97`, `docs/spec/persistence-and-recovery.md:261` (`observing` lines).

## Plan (each test seen failing first)

1. Failure type, step loop, texts; element and worker use them; dispatcher, probe, fake; dispatch test.
2. Reports rules and tests; watcher closure, worker and window-system plumbing; dropped counts.
3. e2e fixtures and oracle test, docs, targeted checks.

## Defaults taken

- Dropped line at the default level (notice), category `observing`; registration line `.error`.
- The once-per-app rule lives per worker: a worker lasts while its app is scanned, so an app that leaves the scan and comes back writes again.
- `setPosition` (the debug probe) carries points too.

## Risks

- `slow-app-moves` Issue 01 retries on `.cannotComplete`: after this, the dispatcher sees `AccessibilityFailure`; whoever lands second unwraps `.error`.
- The AX paths themselves have no seam: only the pure parts are tested.

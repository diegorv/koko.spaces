# Issue 05 discovery

Builds on Issue 04 (work/04: observation shape, eligibility, `WindowSystem` seam, `FakeWindowSystem`, launch on grant). The core does not change. New files unless a line is given.

## Files
- `Sources/KokoPlatform/Accessibility/` (the only folder allowed to name `AXUIElement`/`AXObserver`):
  - `AccessibilityWorker.swift`: one `Thread` + `CFRunLoop` per pid (a `Port` keeps the loop alive until `stop()`); `run(_:)` bridges a body to `async throws` with a checked continuation in a `Mutex` slot, so a cancelled call resumes at once even while the thread is stuck in a hung app. The app element is created on the thread per call, with the 1 s messaging timeout. Bridging adapted from AeroSpace `runLoop.swift`.
  - `AccessibilityElement.swift`: Plonk `WindowAccess` trimmed to the read side, plus `_AXUIElementGetWindow`, settable position and `AXFullScreen`; reads an app's `[WindowCandidate]`.
  - `AccessibilityError.swift`: `cannotComplete` (what a messaging timeout returns), `failed(code:)`.
- `Sources/KokoPlatform/WindowSystem/`:
  - `AppAnswer+Reading.swift`: the pure mapping, `Result<[WindowCandidate], any Error>` -> `AppAnswer` (any failure, timeout included, is `notAnswering`).
  - `WindowScan.swift` + `WindowScanError.swift`: reads every app concurrently, each raced against `answerTimeout` (1 s); the loser is cancelled. Shared by the live and the fake window system.
  - `WindowListReader.swift`: Plonk `WindowServer`, `@concurrent` read of every CG window (id, pid, layer, bounds) plus the ported `isSameFrame`.
  - `LiveWindowSystem.swift:3-13`: regular apps from `NSWorkspace`, one worker per pid (stopped when the app goes), CG list first, then the scan; layer joined by window id; process start from `sysctl`; locked and mouse-down read.
- `scripts/lint.sh`: the AX fence over `Sources` and `Tests`.
- `Tests/KokoPlatformTests/Support/FakeWindowSystem.swift:7-29`: `hungPIDs`, records observations, answers through `WindowScan`.
- Tests: `AppAnswerReadingTests`, `WindowListReaderTests` (Plonk frame-match), `AccessibilityWorkerTests`, `EngineTests` (hung app).
- `THIRD_PARTY_NOTICES.md`: Plonk wrapper and window-list reader; AeroSpace per-app thread pattern.

## Plan (one commit per step, test first)
1. Mapping + `AppAnswerReadingTests` (table).
2. `WindowScan` + fake hang + Engine hung-app test.
3. Worker + `AccessibilityWorkerTests` (value comes back; cancel returns while the thread is busy).
4. Wrapper, window-list reader + frame-match test, live window system, notices.
5. Lint fence; demo the failure, revert.

## Prior art
`EngineTests` (fake trust, `launching`), Plonk `AppRuleTests.theSameFrameThroughTwoAPIsIsTheSameWindow`.

## Defaults taken
- Per-app deadline 1 s, equal to the messaging timeout (spec gives no number).
- Any read failure is `notAnswering`, including `kAXErrorNoValue` on the windows list: gone is decided by the CG list, so this never loses a window.
- A window attribute that cannot complete fails the whole app; one with no value skips that window (no frame) or reads as false/nil.
- An AX window the CG list does not list is left out (closing); its layer otherwise comes from the CG entry with the same id.
- koko's own process is not scanned (AX into itself); frontmost window stays nil until the Issue that uses it.
- "owner" read as the owner pid; Plonk's owner name is dropped (nothing reads it). The frame match has no caller yet; it is ported because the Issue asks for it.

## Found while building
- `Thread` is not `Sendable`: the worker keeps it as `nonisolated(unsafe) let` with a `// Safety:` comment (the only one in the tree). The worker stops its thread in `deinit`, so `LiveWindowSystem` only drops workers of apps no longer scanned.
- The AX reads run through `AccessibilityWorker.windowCandidates(isAppHidden:layers:)`, so the live window system never names an AX type.
- Hung fakes end after 10 s (`FakeWindowSystem.hangTime`, the worker test's 5 s), not never, so a scan or a call that waits fails its test instead of stalling the suite. Mutations checked: a scan with no deadline fails the Engine test; a cancellation that does not resume fails the worker test.
- Lint fence demo: a comment naming `AXUIElement` appended to `LiveWindowSystem.swift` failed with `error: Sources/KokoPlatform/WindowSystem/LiveWindowSystem.swift: AXUIElement and AXObserver stay in Sources/KokoPlatform/Accessibility/ (SW-5): ...`; reverted.

## Risks
- The live read side runs only on a real Mac with the grant (SW-24): `_AXUIElementGetWindow`, `AXFullScreen`, and the 1 s deadline against real apps are not covered by tests.

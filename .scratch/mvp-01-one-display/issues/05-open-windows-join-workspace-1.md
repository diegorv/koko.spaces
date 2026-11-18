# 05: Open windows join Workspace 1, through the live scan

**What to build:** after the grant, koko reads the real windows on the main display through Accessibility and the CoreGraphics window list. On first launch the menu then shows "Workspace 1 · n windows" for the windows it now manages, and nothing moves. A slow or hung app never stalls the scan: it is reported as not answering, and its windows keep their state.

**Blocked by:** 04

**Status:** resolved

**Notes:**

- **Per-app Accessibility worker** (SW-4, SW-5, SW-6), following AeroSpace's per-app thread pattern:
  - one `Thread` with its own run loop per target app;
  - calls bridged to `async throws` with checked continuations and cancellation handlers;
  - a messaging timeout of 1 s on every app element;
  - `AXUIElement` values never leave that thread. Only ids and `Sendable` snapshots cross it.
- **App answers**: a pure mapping from a worker's result to the app's entry in the observation. A timeout or an AX error that means "cannot complete" becomes `notAnswering`; a successful read becomes `answered(windows)`, which may be empty. An app is never reported as having no windows because it did not answer.
- **Copied from Plonk** (SW-44, notices updated):
  - the Accessibility wrapper, extended with the CoreGraphics window id read through `_AXUIElementGetWindow` (ADR-0004);
  - the CoreGraphics window-list reader (window id, pid, bounds, layer, owner), with its frame-match test. Reading the list is CPU work that is not AX, so it is `@concurrent` (SW-45).

  Titles come from Accessibility, because CoreGraphics titles can be empty without Screen Recording.
- **Live window system, read side**: scans every regular app through its worker and builds the observation the core expects (Issue 04).
- **Lint fence**: the lint script also fails, naming the file, when `AXUIElement` or `AXObserver` appears outside the folder that holds the worker and the wrapper.

**User stories:** 16, 20, 66 (hung app part), 67, 84.
**Glossary:** window, managed window, tracked window, live binding, observation, window system.
**Rules:** SW-3, SW-4, SW-5, SW-6, SW-10, SW-11, SW-15, SW-22, SW-27, SW-37, SW-38, SW-44, SW-45; ADR-0004.

- [x] Tests of the app-answer mapping: a timeout and a "cannot complete" error become `notAnswering`; a successful read with two windows and one with none become `answered` with two and zero windows.
- [x] An Engine test with `FakeWindowSystem`: when one fake app hangs past the timeout, the observation reports that app as `notAnswering`, the other apps as answered, and the scan finishes without waiting for the hung app.
- [x] Plonk's frame-match test is ported; the copied files start with source comments; the notices file is updated.
- [x] The lint script passes on the tree. Temporarily mentioning `AXUIElement` in a file outside the worker and wrapper folder makes it fail with a message naming that file (shown in the build report, then reverted).
- [x] Every `@unchecked Sendable` or `nonisolated(unsafe)` carries a `// Safety:` comment (SW-10); a search of the sources finds none without one.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-18, branch `issue/05-open-windows-join-workspace-1`: open windows are read through the live scan (per-app `AccessibilityWorker` threads, `WindowScan` with a 3 s deadline, app-answer mapping to `notAnswering`/`answered`) and join Workspace 1; Plonk's frame-match test ported; lint fence keeps AX types in the accessibility folder. Fix round after review 1: scan deadline raised to 3 s, `frontmostWindow` and empty-bundle-id behaviour recorded in comments, two worker tests added (cancelled call never runs, thread stops on release). Tests: full `swift test` at fe732d6 exit 0 (Swift Testing 37 tests/10 suites and 83 tests/13 suites, all passed); build, lint and targeted files pass. Reviews: round 1 APPROVED, round 2 APPROVED (one nit, hang-test margin about 1.8 s, left as is).

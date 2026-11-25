# 11: Switching moves real windows, from the menu

**What to build:** clicking a workspace in the menu switches the real desk: its windows come back to their places, every other managed window is parked, and its most recently focused window gets focus. "New workspace" in the menu gives an empty desk that the user fills by opening windows. This is the first build the user can try for real: Workspace 1 holds the desk, New workspace gives an empty one, and the menu flips between them.

**Files:** Sources/KokoPlatform/, Sources/KokoSpaces/, Sources/KokoCore/StatusMenu/, Tests/KokoPlatformTests/, Tests/KokoCoreTests/StatusMenuModelTests.swift, THIRD_PARTY_NOTICES.md

**Blocked by:** 07, 10

**Status:** resolved

**Notes:**

- **Live window system, write side** (SW-4), executed on the target app's worker, built on the position write from Issue 06:
  - restore: size, then position, then size again, with the app's enhanced-user-interface flag turned off around the move and put back to its previous value afterwards (AeroSpace, copied with a source comment, notices updated);
  - park: position only;
  - focus: raise the window and activate its app.

  Each effect becomes a pure plan (an ordered list of AX steps) that the worker executes, so the order is tested without AX.
- **Engine**: dispatches effects through the live window system once trusted.
- **Menu**: workspace rows switch on click (`switchTo`), and a "New workspace" item sends `newWorkspace` and shows "⌃⌥⌘N". The hotkey itself comes in Issue 13.

**User stories:** 22, 50, 51, 52, 77.
**Glossary:** switch, park / parked, effect, window system, status menu model.
**Rules:** SW-4, SW-5, SW-6, SW-15, SW-22, SW-40, SW-44; ADR-0003, ADR-0005.

- [x] Restore-plan tests: a restore is, in order, turn the enhanced-user-interface flag off, set the size, set the position, set the size, put the flag back to its previous value; when the flag was already off, it is not touched. A park is one position step. A focus is a raise, then an app activation.
- [x] Status menu model tests: each workspace row carries a `switchTo` action for its workspace; the "New workspace" item carries `newWorkspace` and shows "⌃⌥⌘N".
- [x] An Engine test with `FakeWindowSystem`: choosing a menu row sends its event into the stream, and the resulting effects reach the window system in the order of Issue 10.
- [x] The AeroSpace copy starts with its source comment and the notices file is updated.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-18, branch `issue/11-switching-moves-real-windows`: effects run through pure AX plans (restore, park, focus) executed by the accessibility worker; the Engine dispatches them through the live window system once trusted; menu rows switch and "New workspace" (⌃⌥⌘N) sends `newWorkspace`. Fix round: shortcut modifiers come from `StatusMenuModel.shortcutModifiers`, switching is disabled while untrusted (`canSwitch`), `AccessibilityStep` moved to its own file. Tests: `swift test` at 087c1d5 exit 0 (92 tests and 153 tests in 21 suites, no failures). Reviews: round 1 APPROVED, round 2 APPROVED.

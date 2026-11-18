# 06: Debug submenu with platform probes

**What to build:** the menu gets a Debug submenu that lists the windows koko tracks (app, title, CoreGraphics window id, workspace) and offers three probes: register ⌃⌥⌘1 and bare Esc for 10 s, listen to the mouse for 10 s, and move the front window by 20 pt and back. Each probe reports what happened on the HUD. The probes use the real hotkey wrapper, mouse tap and Accessibility position write that later Issues turn into services, so the platform check in Issue 07 confirms the code koko will actually run.

**Blocked by:** 05

**Status:** resolved

**Notes:**

- **Hotkey wrapper** (SW-8): Plonk's Carbon `RegisterEventHotKey` pattern in a small wrapper that checks the hotkey signature (SW-44, notices updated). It is installed on the main run loop and entered with `MainActor.assumeIsolated`. A failed registration is reported with its status code, never ignored.
- **Mouse tap** (SW-8): Plonk's event tap, copied (SW-44, notices updated), made main-actor, listen-only, for mouse events only (down, dragged, up), with its port invalidated on teardown and re-enabled after a timeout. It never listens to keyboard events: modifier flags are read from the combined session state instead (`CGEventSource.flagsState`), because a keyboard tap may trigger the Input Monitoring prompt.
- **Position write**: the worker's call that sets one window's position, which Issue 11 builds restore and park on.
- **Probes**, run only while trusted, each ending by itself after 10 s on an injected clock:
  - "Register hotkeys": registers ⌃⌥⌘1 and bare Esc; each press shows "⌃⌥⌘1 pressed" or "Esc pressed"; a failed registration shows its status code;
  - "Listen to the mouse": counts mouse downs and drags, and notes whether ⇧ was down during a drag, then shows "Mouse: n downs, m drags, ⇧ seen" (or "⇧ not seen");
  - "Move the front window": moves the frontmost tracked window by 20 pt to the right and back, then shows "Moved window n by 20 pt and back" or the AX error.
- **Tracked windows**: a pure debug window list model of the state, one row per tracked window with its app, title, CoreGraphics window id and workspace name, ordered by workspace number, then app.
- The Debug submenu sits above Quit in every MVP 01 build.

**User stories:** 99.
**Glossary:** tracked window, live binding, HUD, service, platform check.
**Rules:** SW-8, SW-10, SW-11, SW-15, SW-16, SW-22, SW-28, SW-37, SW-44.

- [x] Debug window list model tests: one row per tracked window with app, title, CoreGraphics window id and workspace name, ordered by workspace number, then app.
- [x] Probe text tests: the exact HUD texts above for each outcome, including a failed hotkey registration with its status code and a refused window move.
- [x] Probe tests with a fake hotkey service, a fake mouse tap, a fake window system and an injected clock: the hotkey probe registers ⌃⌥⌘1 and Esc and unregisters both after exactly 10 s; a fired hotkey produces its HUD text; the mouse probe stops after 10 s and reports its counts; the move probe makes exactly two position writes, out and back.
- [x] A test with a fake trust source: no probe starts while untrusted.
- [x] The mouse tap's event mask holds mouse event types only (no key-down, key-up or flags-changed type), checked by a test on the mask value.
- [x] The copied files start with source comments; the notices file is updated.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-18, branch `issue/06-debug-submenu-with-platform-probes`: Debug submenu with the window list and the hotkey, mouse and move platform probes delivered. Review round 1 CHANGES_REQUESTED, fix round ran, round 2 APPROVED with no findings. Full suite: 87 tests in 14 suites passed (exit=0).

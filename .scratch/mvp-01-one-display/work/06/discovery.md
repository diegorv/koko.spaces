# Issue 06 discovery

Builds on Issue 03 (work/03: Engine, `Scheduler`, `TrustSource`, `HUD` fakes) and Issue 05 (work/05: worker, AX wrapper, `WindowSystem`, `FakeWindowSystem`). New files unless a line is given.

## Files
- Core: `Debug/DebugWindowList.swift`, the pure list of tracked windows (app = bundle id, title, CG window id, workspace name), by workspace number (unnumbered last), then app, then window id.
- Platform:
  - `Hotkeys/{Hotkey, HotkeyRegistry, HotkeyError, CarbonHotkeyRegistry}`: Plonk `HotkeyManager` trimmed to register one key and unregister it, with a 'KOKO' signature check; failures throw the `OSStatus`.
  - `MouseTap/{MouseEvent, MouseTap, MouseTapError, LiveMouseTap}`: Plonk `EventTap`, main-actor, listen-only, left down/dragged/up only; port invalidated on stop; re-enabled after a timeout.
  - `Accessibility/AccessibilityElement.swift`: position write for one window by CG id, and the focused window's id; `AccessibilityWorker+Windows.swift` bridges both.
  - `WindowSystem/WindowSystem.swift:7-13` gains `setPosition(of:to:)`; `LiveWindowSystem.swift:47-53` fills `frontmostWindow` (focused window of the frontmost app, read only when that app answered the scan) and writes positions on the app's worker.
  - `Debug/{DebugProbes, ProbeText, MouseProbeCounts}`: the three probes over the Engine (trust, state, window system, HUD, scheduler) plus a hotkey registry, a mouse tap and a ⇧ reader.
- App: `StatusMenu.swift:31` draws the Debug submenu before Quit; `KokoSpacesApp.swift:16-22` builds the probes.
- Tests: core `DebugWindowListTests`; platform `ProbeTextTests`, `DebugProbesTests`, `LiveMouseTapTests` (mask); fakes `FakeHotkeyRegistry`, `FakeMouseTap`; `FakeWindowSystem` records position writes and takes a front window.
- `THIRD_PARTY_NOTICES.md`: hotkey wrapper and mouse tap.

## Plan (one commit per step, test first)
1. Debug window list model + tests.
2. Probe texts + tests.
3. Seams, fakes, `DebugProbes` + tests (hotkey, mouse, move, untrusted).
4. Live hotkey registry, mouse tap + mask test, AX write and focused window, notices.
5. Menu and composition root.

## Prior art
`StatusMenuModelTests` (core projection), `EngineTrustTests` / `EngineTests` (Engine on fakes, `FakeScheduler.advance`).

## Defaults taken
- Texts not given by the Issue: "⌃⌥⌘1 not registered (status -9878)", "Mouse tap not created", "No tracked window in front", "Move failed: AX error -25204" (`cannotComplete` reported as `kAXErrorCannotComplete`). "n downs, m drags" stays plural for every n, as written.
- "Frontmost tracked window": the focused window of the frontmost app, if koko tracks it. Not the CG list order: Apple documents front-to-back only for the on-screen options, and the list is read with `optionAll`.
- Origin for the move: the window's CG bounds from a fresh observation (the tracked frame may be stale). Out and back with no pause.
- A probe started while it is running does nothing; probe buttons are disabled while untrusted, and the probes check trust themselves.
- Seam names: `HotkeyRegistry` (the Issue's "hotkey service"; `Service` already means start/stop on trust edges), `MouseTap`.
- The Debug submenu is drawn by the view, not added to `StatusMenuModel`, so the model's items are unchanged.

## Risks
- Carbon hotkeys, the tap, the AX write and the focused-window read run only on a real Mac (SW-24): Issue 07 checks them.

## Found while building
- ⇧ is injected into `DebugProbes` as a closure (`LiveMouseTap.isShiftDown` live, `Support/FakeShiftKey` in tests), so the fake mouse tap stays mouse-only.
- The probes have no `deinit`: they live as long as the app, their scheduled ends hold `self` weakly, and the move task ends after two writes.
- A `do throws(HotkeyError)` block needs a plain `catch` with a `switch`; a `catch .registrationFailed(let status)` pattern is not accepted as exhaustive.

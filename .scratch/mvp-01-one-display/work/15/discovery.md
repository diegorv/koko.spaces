# Issue 15 discovery

The platform half of Issue 14 (work/14 fixed the `PointerEvent` shape and the pure drag tracker). Services follow Issue 13's `HotkeyService` (work/13); the menu-open re-read follows Issue 19's `LaunchAtLogin` (work/19). New files unless a line is given.

## Files
- `MouseTap/MouseEvent.swift:3-7`: each case carries the cursor location (`CGEvent.location`, already the core's top-left space, SW-41). `LiveMouseTap.swift:81-90` passes it; `Debug/MouseProbeCounts.swift:16-24` and `DebugProbesTests` follow.
- `WindowSystem/WindowSystem.swift:14-16`: `windowList()`, the on-screen CoreGraphics list front to back; `WindowListReader.swift`: `onScreenEntries()` (`optionOnScreenOnly`, front to back as Plonk's `WindowServer.swift:25-31` relies on); `LiveWindowSystem.swift:62`, `FakeWindowSystem` (its table, in app order).
- `Pointer/PointerService.swift`: a `Service` owning the mouse tap. Each mouse event is handled in order on a chain of stored tasks (`handling`): down reads the list and resolves `windowUnderCursor`; dragged reads the grabbed window's bounds (a drag with a newer mouse event queued behind it is skipped); up sends `up`, then asks for one observation. ⇧: the first drag after a down starts a 30 Hz timer on the injected scheduler that reads the flags (at once, then every 1/30 s) and queues `shiftChanged` only on a change from the last reading (⇧ up at the grab); down and up stop it. Output goes through two closures (`onPointer`, `onMouseUp`) so a test can count events; `connect(to:)` wires them to the Engine weakly.
- `ZoneOverlay/ZoneOverlayAppearance.swift` (fade 0.12 s in / 0.09 s out, zero under Reduce Motion; Plonk's six-colour palette) and `ZoneOverlay/ZoneOverlay.swift` (copied from Plonk `ZoneOverlay.swift`, trimmed: no config, no picker, no names): a `Service` that draws `ZoneOverlayModel(engine.state)` through `Observations` on one click-through non-activating panel.
- `NativeTiling/LiveNativeTilingDetector.swift:33-41`: also re-reads on `NSMenu.didBeginTrackingNotification`. `Support/FakeDefaultsReader.swift` becomes a class so a test can change it.
- `KokoSpaces/KokoSpacesApp.swift:26-44`: builds the pointer service and the overlay and adds both to `services`.
- `THIRD_PARTY_NOTICES.md`: the zone overlay entry.

## Plan (test first, one commit per step)
1. Mouse events carry their location -> `DebugProbesTests`.
2. `windowList()` on the seam, live and fake -> typecheck.
3. `PointerService` -> new `EnginePointerTests` (grant/revocation, down resolves through the fake list, drag frames from the list, up asks for one observation, flags timer).
4. Appearance + overlay panels + notices -> new `ZoneOverlayAppearanceTests`.
5. Menu-open re-read -> `LiveNativeTilingDetectorTests`.
6. Composition root -> typecheck.

## Prior art
`EngineHotkeyTests` (fake trust source + real service), `EngineObservingTests` (`launchedEngine`, `await engine.scanning?.value`), `DebugProbesTests` (`FakeShiftKey`, `FakeScheduler`), `LaunchAtLoginTests` (posted menu notification).

## Defaults taken
- A down over the bare desktop or an unmanaged window is still sent (the core decides); drags then read frames only when a window was grabbed. Every mouse-up asks for one observation, grabbed or not.
- An up whose window is gone from the list carries the last frame read.
- The overlay panel covers the zones' union on the main display, at Plonk's `.screenSaver` level; zones keep Plonk's numbers.

## Risks
- Real taps, panels, fades and Reduce Motion are checked by hand (SW-24). A tap mid-drag at start sees drags without a down; they start no timer and carry no window.
- Revocation mid-drag leaves the core's drag armed or moving until the next down; the overlay hides on stop.

# 04: The focus border is back below its window after a click, ⌘Tab or activation

**What to build:** When the outlined window is raised with no change of koko's state, the border goes back directly below the window at the next event koko already receives, so the ring has no gaps where the windows the window jumped over lie. The draft's 250 ms timer, which does this today, goes. See `../spec.md`, "Re-ordering without a change of state", and `../evaluation.md`, section 4 (G2, G4, G5).

Issue 03's restack counter (part of the border's drawing, so a bump orders the panel below its current window again) gains two triggers:

- **G2, every activation.** After every `.activated` the Engine processes, whatever the core did with it: changed the state, changed nothing, or dropped it as read before koko parked the window. The bump comes from the Engine's own processing, `process(_:scanAskedAt:foreground:)` (`Sources/KokoPlatform/Engine/Engine.swift:404`), so every source is covered: an AX focus change (sent at once, `Sources/KokoPlatform/Observing/LiveObservationTriggers.swift:109-113`, and again after its scan) and a scan's activation after ⌘Tab or a Dock click (`Sources/KokoPlatform/Engine/Engine+Observing.swift:93-98`). An app reporting that the already-focused window became focused again is the case it exists for.
  - Each such activation also schedules **one delayed second bump, 100 ms later**, through the Engine's injected scheduler (`Engine.scheduler`, `Engine.swift:86`; `Scheduler.schedule(after:_:)`, `Sources/KokoPlatform/Scheduling/Scheduler.swift:11`). Issue 00 (E2) measured why: after ⌘Tab, at the activation notice the window is not raised yet; it rises about 50 ms later and leaves the border behind, and an order at +50 ms holds by +100 ms. A Dock activation on the AW2724HF behaved the same. The delay is a named constant.
  - An AX focus change gives two activations (at once and after its scan), and ⌘Tab can add the app activation's scan, whose activation a pending one shares. So one raise gives two or three immediate bumps and as many delayed ones. That is accepted with no merging: each bump redraws and asks the seam for at most one order, and none while the panel already sits directly below its window (Issue 03's check, E2's answer to flicker). A bump while nothing is outlined asks for removal, which the production side skips while the panel is hidden.
- **G5, every mouse-up.** Today a mouse-up reaches the Engine only as a scan request (`PointerService.connect(to:)`, `Sources/KokoPlatform/Pointer/PointerService.swift:90-93`: `onMouseUp` calls `engine?.requestScan()`), and as a pointer-up event only when a window was grabbed (`PointerService.swift:187-193`). The Engine gains a mouse-up entry point that bumps the counter, and `onMouseUp` calls it beside the scan request it already makes. A press and release coalesced into one turn otherwise leave no redraw. No delayed bump here: the click raised the window at mouse-down.

**The timer goes.** Once both triggers are in, remove the `checking` task from `Sources/KokoPlatform/ZoneOverlay/FocusBorder.swift` (on `main` before Issue 03: the property at lines 27-30, the loop in `start()` at 70-75, its cancel in `stop()` at 104-105), with the init option Issue 03 added to turn it off in tests, and fix the doc comment of `place()` (83-88), which says it runs on a timer. What is accepted without it:

- **G4**, a raise with no event at all (an app raising its own window from code, ⌘` in an app that posts nothing): the ring has gaps where windows overlap it until the next event, never a crossing.
- **The gone-target guard runs only on a draw.** The timer re-checked every 250 ms; now `place()` runs only when the drawing changes. Until then the panel keeps its place in the stack (only an order relative to a gone id puts it in front, E5), so a gap is a ring around an empty spot, never a crossing. Each case, read from the code:
  - Minimize, un-minimize, hide, un-hide: Accessibility's miniaturized and deminiaturized notifications and NSWorkspace's hide and unhide ask for a scan (`Sources/KokoPlatform/Accessibility/AccessibilityWatcher.swift:30`, `Sources/KokoPlatform/Observing/LiveObservationTriggers.swift:47-53`). The scan sets the window left alone or not, and `FocusBorderModel` outlines no left-alone window (`Sources/KokoCore/Drag/FocusBorderModel.swift:21`), so the model changes both ways and the border is removed, then drawn and ordered again. The ring stays around the empty spot only until that scan lands.
  - Close: the destroyed notification asks for a scan that drops the window, and the model changes.
  - Leaving the Space: the panel does not join all Spaces, so it stays on its own Space with its window. An activation on the other Space bumps, the window's id is not on screen, and the guard hides the panel. Coming back, macOS activates the front app there, or its focused window changes: the bump orders the panel below its window again.
  - Not covered, accepted: a Space change or a window moved to another Desktop in Mission Control that posts no activation and no focus change. The state does not change (koko keeps windows its app leaves out because they are on another Space), so the ring stays around the empty spot, or stays hidden after coming back, until the next activation, mouse-up or state change. A periodic check is what option 5 was, rejected for the final build.
  These cases are inferred from E4, E5 and the code, not observed without the timer, so they are in the manual check below.

**Files:** Sources/KokoPlatform/Engine/,Sources/KokoPlatform/Pointer/PointerService.swift,Sources/KokoPlatform/ZoneOverlay/FocusBorder.swift,Tests/KokoPlatformTests/,docs/spec/,docs/manual-checks.md

**Blocked by:** 03

Why: the ordering seam and the restack counter must exist, and Issue 03's border service tests give the helper that waits for a draw.

**Status:** ready-for-agent

- [ ] Engine tests with fakes, written first and seen failing. Prior art: `EngineObservingTests` (an Engine on `FakeScheduler`, `.activated(pid: 501, focusedWindow: 11)` at `Tests/KokoPlatformTests/EngineObservingTests.swift:66`) and `EnginePointerTests` (`FakeMouseTap` and a `PointerService` connected to the Engine):
  - an activation of the already-focused window, which leaves `engine.revision` unchanged, bumps the restack counter once at once;
  - after `FakeScheduler.advance(by:)` (`Tests/KokoPlatformTests/Support/FakeScheduler.swift:33`) of 99 ms the counter has not moved again; at 100 ms it has moved exactly once more; advancing further moves it no more;
  - an activation that changes the focus bumps the same way (now and 100 ms later);
  - a mouse-up with no grabbed window bumps the counter once;
  - a mouse-up after a drag of a grabbed window bumps it once.
- [ ] Test: an observation that changes nothing, with no activation and no mouse-up, does not bump the counter, so a scan alone never re-orders the border.
- [ ] `EnginePointerTests."a mouse-up asks for exactly one observation"` (`Tests/KokoPlatformTests/EnginePointerTests.swift:133`) and the rest of the Engine and focus-border tests pass unchanged.
- [ ] The timer is gone: `grep -n 'Task.sleep\|checking' Sources/KokoPlatform/ZoneOverlay/FocusBorder.swift` prints nothing, and no comment there still says the border re-orders on a timer.
- [ ] The focus-border spec (`docs/spec/focus-border.md`), in the section Issue 03 wrote on the border sitting in the stack, says when the border re-orders: a new drawing, a completed focus effect, koko's own activation, every activation (and again 100 ms later), every mouse-up. It says that a raise with no event leaves gaps in the ring until the next event, never a crossing, and that the gone-target guard runs on a draw. The 100 ms delay gets a row in "Fixed values". Nothing in it mentions a timer.
- [ ] Every `PointerService.swift` line reference in `docs/spec/` points at the lines it names after this change. e908484b already shifted the ones at `docs/spec/eligibility-and-first-launch.md:31` (`:89`), `docs/spec/permissions-and-setup.md:133` (`:92-98`), `docs/spec/windows-come-and-go.md:73` (`:84-90`) and `docs/spec/focus-border.md:91`; the `LiveObservationTriggers.swift` lines on the first and third of those lines are re-pointed too, after Issue 03's observer.
- [ ] Issue 03's entry in `docs/manual-checks.md` gains:
  - the border is whole after a click on the outlined window while it was behind a free window;
  - the border is whole after ⌘Tab back to it and after a Dock click on its app;
  - closing, minimizing and hiding the outlined window leaves no ring in front of other windows, and the ring returns after un-minimizing or un-hiding;
  - after going to another Desktop and back, the ring is directly below its window; a window moved to another Desktop in Mission Control leaves no ring in front of other windows;
  - no flicker while clicking and typing in the outlined window.
- [ ] Multi-display, stated in the focus-border spec: the restack tests use one display; the delayed order rests on E2 (on the AW2724HF as main display, the MacBook to its left) and on E6's Dock activation on the AW2724HF in arrangement B of `docs/manual-checks.md`; ⌘Tab and clicks in arrangement B, arrangement A, the MacBook's own screen and three displays are not checked.

E2E: day-01, day-02, displays-01

The three scenarios check the border after each raise: day-01 after its activations (the ⌘Tab stand-ins c23, c24) and its zone cycle, day-02 after each cycle press, displays-01 as the border follows the keyboard between the screens. Without the timer, a border the guard left hidden after those raises fails their border checks. They find the border by its frame only, so its place in the stack stays a hand check.

## Comments

# 04: The focus border is whole again after a raise that changes no state

**What to build:** After the outlined window is raised above its border by a click or by ⌘Tab back to it, and koko's state does not change, the border is ordered directly above the window again, so its inner half shows. Without this the border stays thinner until the next change of the drawing, though it never crosses a window. See `../spec.md`, "Re-ordering without a change of state", and `../evaluation.md`, section 4.

Issue 03's restack counter is bumped by two more triggers:
- **G2, an activation.** After every activation the Engine handles, whether or not it changed the state: for example, an app reports that the already-focused window became focused again. The bump comes from the Engine's processing of the activation.
- **G5, a mouse-up.** On every mouse-up. Today a mouse-up reaches the Engine only as a scan request, and a pointer-up event only when a window was grabbed. So the pointer service gains a mouse-up entry point on the Engine that bumps the counter, beside the scan request it already makes. A press and release coalesced into one turn would otherwise leave no redraw.

If Issue 00 (E2) found that an immediate order does not stick after a click or ⌘Tab, each of these bumps also schedules one delayed second order, with the delay E2 measured, through the scheduler Issue 03 injected. If E2 found visible gaps that event hooks cannot close, that is a new Issue for option 5, not this one.

A raise with no event at all (G4: an app raising its own window from code with no focus change) stays accepted. It leaves a thin border until the next event.

**Blocked by:** 03

Why: the border must be in the stack, and the restack counter must exist.

**Status:** ready-for-agent

- [ ] Engine tests with fakes, written first and seen failing:
  - an activation that changes nothing bumps the restack counter;
  - a mouse-up with no grabbed window bumps it;
  - a mouse-up after a drag bumps it.
- [ ] Test: an observation that changes no focus and comes with no mouse-up does not bump the counter, so the border is not re-ordered on every scan.
- [ ] Border service test with a fake ordering seam: with no outlined window, a counter bump asks for nothing.
- [ ] If Issue 00 asked for it: a test with the fake scheduler that each bump schedules exactly one delayed second order, with the measured delay.
- [ ] The focus-border spec says when the border re-orders, and that a raise with no event leaves a thin border until the next event.
- [ ] Issue 03's manual-check entry gains: the border is whole after a click on the outlined window that was behind a free window, after ⌘Tab back to it, and after `koko focus` on the already-focused window.
- [ ] Multi-display: the tests use one display. The manual check is on the MacBook, and on the AW2724HF only if E6 ran.

E2E: day, day-02

## Comments

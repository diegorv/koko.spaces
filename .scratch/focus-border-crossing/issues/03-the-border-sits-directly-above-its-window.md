# 03: The focus border sits in the window stack directly above the window it outlines

**What to build:** The crossing goes away. Any window in front of the focused zoned window is in front of its border too: a Chrome bubble or omnibox popup, a free window, another app's window, a second window of the same app, picture-in-picture. The border looks as it does today: same colour, width, corner radius 12, stroke centred on the edge. After every koko focus (switch, send, cycle, `koko focus`, an activation of a sibling), the border is whole. See `../spec.md`, "The focus border model carries the outlined window's identity", "The border panel", "Re-ordering without a change of state" and "Docs updated with the level change".

- **The model.** It carries the outlined window's CG window id from its live binding (ADR-0004), beside the frame, and is nil when nothing is outlined. Two windows at the same frame, or a native-tab swap that re-points the window key to a new id, give different models.
- **The panel.**
  - Its level is the normal window level (CG layer 0).
  - Its configuration (level, collection behaviour, click-through) moves from the service's initializer into the panel type, so a test can check it on a constructed panel.
- **The ordering.** Every draw orders the panel directly above the outlined window's id, through one small injected ordering seam (order above a window id; remove). Production uses AppKit's relative ordering, and "front regardless" is gone.
- **The restack counter.** The Engine keeps an observed counter, outside the core state and never persisted, that is part of the border's drawing. In this Issue it is bumped once each time the effect dispatcher completes a focus effect. The dispatcher counts completed focus effects today but has no completion callback, so it gains one.
  - Why it is here and not in Issue 04: the model changes when the state changes, before effects run. Without the counter, the order would land before koko's own raise on every switch, send and cycle, and the nightly would ship a thin border after every koko focus.
  - If Issue 00 (E2) measured that a programmatic raise needs a delayed second order, this bump schedules one with that delay, through an injected scheduler. The existing fake scheduler serves in tests.
- **What Issue 00 decided** (in its Comments and the amended spec):
  - the collection behaviour from E3 and E4. A normal-level window does not ignore the cycle by default;
  - Space and Stage Manager handling from E4;
  - hiding the panel when its target id is not on screen, only if E5 showed the panel jumps to the front;
  - the rule for koko's own activation, only if E8 showed the panel jumps to the front;
  - the multi-display statement from E6.
- **Docs.**
  - The focus-border spec: "The border never gets in the way", the fixed-values row for the level, the Open points on Spaces and on the level, and the multi-display section as E6 showed.
  - The zone-resize spec: the border leaves the list of overlays above the normal layer (Issue 01 already says it is skipped by id).
  - The panel's doc comment.
  - A new entry in the manual checks document:
    - a free window over the edge of the focused zoned window covers the border;
    - a Chrome bubble and the omnibox popup cover it;
    - opening koko's Settings does not bring the border to the front;
    - dragging and resizing the focused window still work;
    - no flicker;
    - the border is whole after a workspace switch;
    - what Issue 00 decided about Mission Control and Spaces;
    - the "verify on each macOS major" check that relative ordering against another app's window still works.

Not in this Issue: re-ordering after an activation that changes no state and on every mouse-up (Issue 04). Until 04 lands, a click or ⌘Tab that raises the outlined window with no change of state leaves the inner half of the stroke hidden until the next change of the drawing. The mouse-up after a press on a tracked window already redraws, because the press hides the border while a drag is armed.

**Blocked by:** 00, 01, 02

Why: 00 for its decisions, and because E1 must not have stopped the plan; 01 because otherwise a press on the focused window arms nothing; 02 because otherwise the e2e border checks break.

**Status:** ready-for-human

Held until Issue 00's experiments are run with the owner: relay marked 00 done when its probes merged, and the ledger cannot reopen it. Set this back to `ready-for-agent` once 00's outcomes are recorded and this Issue is amended.

- [ ] Model tests, written first and seen failing:
  - the model carries the outlined window's CG id;
  - it is nil when nothing is outlined;
  - two windows at the same frame give different models;
  - a native-tab swap (same window key, new id) changes the model.
- [ ] Border service tests with a fake ordering seam. They need a new helper that waits for a draw, because no test drives the service's observation loop today:
  - a drawing with an id asks to order above that id;
  - a nil model asks for removal;
  - a changed id at the same frame asks for the new id;
  - a counter bump with an unchanged model asks to order above the same id again;
  - a stop asks for removal.
- [ ] Engine test with fakes: a completed focus effect bumps the restack counter once. The counter is not in the runtime state and not written.
- [ ] A test on the real panel, constructed but never shown: it is at the normal level with the collection behaviour Issue 00 chose.
- [ ] If Issue 00 asked for them, each with a test at the service or Engine seam:
  - a target id missing from the on-screen list hides the panel;
  - the active-Space change does what Issue 00 decided;
  - koko's own activation does what E8 decided;
  - a delayed second order after a focus effect.
- [ ] The existing focus-border tests (frame, coordinate flip, unconstrained frame) pass unchanged.
- [ ] The focus-border spec, the zone-resize spec, the panel's doc comment and the manual checks document are updated as listed above. No sentence still says the border floats above normal windows.
- [ ] Multi-display, stated per behaviour in the focus-border spec:
  - the ordering is hand-checked on the AW2724HF in arrangement A if E6 ran, or the spec says it is not;
  - arrangement B and three displays are not checked;
  - the display spill is unchanged.

E2E: full, build-01, displays-01, zones-01, zones-02

## Comments

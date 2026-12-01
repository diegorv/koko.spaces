# 02: The e2e harness and the smoke scripts find the border without relying on its layer

**What to build:** The live e2e suite and the smoke scripts keep working once the focus border is a layer-0 window (Issue 03). They pass unchanged against today's layer-3 border. See `../spec.md`, "The e2e harness and the smoke scripts".

**One rule identifies the border, with no target needed.** Most callers do not know which window is outlined, and at layer 0 the rule must also tell the border from koko's normal-level Settings and setup windows. The rule:
- a window owned by koko's pid, on screen,
- whose frame equals some other on-screen layer-0 window's frame outset by half the configured border width, ±2 pt.

The TypeScript fixtures have it in one place, the native helper has its counterpart, and the smoke scripts have theirs. The border check that knows its target (border problems) keeps checking that exact window, by this rule instead of layer 3. If Issue 00 switches to option 3 (stroke fully outside), the outset in the rule changes with it.

**Callers that use the rule:**
- the shown-borders fixture, instead of layer 3. It still ignores tiny or off-display koko windows, as today;
- the window-frames and frames-held fixtures, which leave the border out;
- the desk oracles (owner windows that must stay still; windows off every display), which leave it out;
- the native helper's top window at a point (grab points, desktop clicks, the protected-app check) and its drag planner's edge neighbours and neighbour in front, which skip it;
- the smoke scripts:
  - koko's overlays, with no non-zero-layer requirement. The zones smoke's "no overlay" check must not turn true because an open Settings window is at layer 0;
  - the bare-point and covers checks, which leave it out. Otherwise the smoke would try to move koko's border by Accessibility to clear a point;
  - the displays smoke's frames per screen, which leave it out.

**Not changed, but re-checked by the implementer:** the review inferred these need nothing.
- the join oracle's unmanaged windows, which have no consumer outside its tests;
- build-01's window list, which is read while koko is not running;
- the native helper's front-window guards, which filter by the front app's pid and matter only when koko is frontmost.

**Why this Issue has an E2E line** although it changes only the harness: it changes the oracles and fixtures every listed scenario relies on, so only a live run shows it did not weaken them.

**Blocked by:** None (can start immediately).

**Status:** ready-for-agent

- [ ] The border rule exists once per language (TypeScript fixtures, native helper, smoke Python), with a test (or a self-check, where the harness has no test runner) for:
  - a layer-0 koko entry around another window: is the border;
  - a layer-3 one: is the border;
  - a koko window not around any window (Settings): is not;
  - another app's window: is not.
- [ ] Every caller listed above uses it, and none still filters the border by layer 3 or by a non-zero layer.
- [ ] The layer-0 frame sets and the desk oracle never report the border as a moved, gone or off-display owner window.
- [ ] A grab point or an edge drag on the focused zoned window is not refused because of the border.
- [ ] The smoke scripts' zones check still finds the border, and no smoke step moves a koko window.
- [ ] The not-changed callers above were re-checked, and the result is noted under `## Comments`.
- [ ] Multi-display: displays-01 runs on two screens. Arrangement B and three displays are not covered.

E2E: full, build-01, displays-01, zones-01, zones-02

## Comments

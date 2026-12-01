# 01: The drag tracker skips the focus border's own window

**What to build:** koko's drag tracker never takes the focus border panel as the window under the cursor or as a resize candidate, whatever its layer. A press on the focused zoned window, or just outside its edge in the border's ring, arms a drag or a resize of that window exactly as today. A press over koko's Settings or setup window still arms nothing.

The filter names the border's own window id, never koko's pid. A pid filter would make a press over the Settings window grab the tracked window underneath, which changes documented behaviour (the zone-resize spec, on overlays and koko's own windows).

Today the border is at layer 3, so the filter changes nothing a person can see. It is the regression guard for the JankyBorders problem before Issue 03 moves the border to layer 0. See `../spec.md`, "The drag tracker skips the border's window".

- The core's window-under-cursor and windows-near-cursor functions take a set of window ids to skip.
- Wiring, which is new because neither service knows the other today:
  - the focus border service exposes its panel's window number (its panel is private);
  - the pointer service takes a closure that returns the ids to skip;
  - the composition root connects the two.
- The pointer service applies the skip set every time it reads the on-screen list: on mouse-down, on each drag step and on mouse-up.
- A panel that was never shown may have no window number yet (Issue 00, E2, logs it). In that case, or when the border service is stopped, the set is empty or holds a stale number. Either is harmless. Nothing is persisted.

**Blocked by:** None (can start immediately).

**Status:** ready-for-agent

- [ ] Core test, written first and seen failing: a layer-0 entry with the border's id in front of a tracked window covering the same point is skipped, and the window under the cursor is the tracked window.
- [ ] Core test: a press in the ring just outside the tracked window's edge, with the border's entry in front, still finds that window as the resize candidate.
- [ ] Test: a press over another koko layer-0 window that is not the border (the Settings window) still arms nothing.
- [ ] Engine pointer test with fakes: with the border's entry in the fake window list in front of the focused zoned window, a mouse-down arms the drag of that window.
- [ ] The existing window-under-cursor and Engine pointer tests pass unchanged.
- [ ] The zone-resize spec's paragraph on what a mouse-down over koko's overlays grabs says that the border is skipped by its window id. Its evidence names the new tests. Issue 03 later takes the border out of that paragraph's list of overlays above the normal layer.
- [ ] Multi-display: the new tests use one display, and the zone-resize spec's evidence says so. No hand check with multiple displays is recorded.

E2E: full, zones-01, zones-02

## Comments

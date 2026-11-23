# 09: The focus border sits on the right display

**What to build:** Found in the hand check on the owner's Mac (2026-11-22, main at 3755a23 and before, arrangement A: MacBook Air main at (0,0), AW2724HF above at (-242,-1080); see Issue 02's Comments). On the MacBook the focus border is right: Chrome at (0,87,1470,803) gets the border window at (-2,85,1474,807). On the AW2724HF it is 954 pt too low, for every window there: Spotify at (-242,-996,960,996) gets the border window at (-244,-44,964,1000) instead of (-244,-998,964,1000); KokoBrain at (-242,-996,1154,996) gets (-244,-44,1158,1000). Its right edge shows as a green line down the MacBook's screen, and the window on the AW has no border. With this Issue, the border outlines the focused window on whichever display holds it.

**Blocked by:** none

**Status:** resolved

**Notes:**

- `Sources/KokoPlatform/ZoneOverlay/FocusBorder.swift` `draw` flips the frame about the first screen's height (956) with `CoordinateFlip.flip`. For (-244,-998,964,1000) that gives the AppKit rect y 954, which is right on paper. The panel ends at AppKit y 0 instead (CG y -44 = 956 - 1000), so something clamps the origin: suspect the panel's frame being constrained to a screen (`constrainFrameRect(_:to:)` or the screen the panel belongs to) rather than the flip. Reproduce before changing the math.
- The x is right on both displays; only y is wrong, so a display above the main one is the case. A display to the left or right of the main one was not tried, and neither was arrangement B (AW2724HF main), which `docs/spec/displays.md` lists as not hand-checked for the border.
- The zone overlay and the build-mode zone numbers on the AW2724HF were drawn in the right place during the same check (they cover (-242,-996,1920,996)), so compare how those panels are placed.

- [x] Test first: a test that fails today pins the border panel's frame for a window on a display above the main one (fixture A's AW2724HF), through whatever seam places the panel, and passes after the fix.
- [x] The border outlines a focused window on the AW2724HF in arrangement A, and the MacBook's border is unchanged.
- [x] `docs/spec/displays.md` and the focus-border spec say where the border is drawn on each display, with the multi-display status per arrangement.
- [x] The typecheck check and the full suite pass.
- [x] Manual check after install (agent on the owner's Mac, recorded in Comments): in arrangement A, focus a window on the AW2724HF and one on the MacBook and record each border window's frame (the smoke probe lists koko's layer-3 window); in arrangement B the same. No green line crosses the other display.

## Comments
- 2026-11-22, owner: run it (triaged to ready-for-agent).
- 2026-11-22, agent (branch issue/09-the-focus-border-sits-on-the-right-display): the border panel is placed on the display that holds the focused window (fixes the frame on a display above the main one), the panel is declared as `FocusBorderPanel`, and `docs/spec` says where the border is drawn per display. Tests: full suite (swift test) passed, 852 tests in 72 suites, 0 failures, at 076f864; build with 0 warnings, lint and FocusBorderTests (3/3) pass. Reviews: round 1 APPROVED, round 2 APPROVED (after a fix round). The manual check on the owner's Mac (arrangements A and B) is still open.
- 2026-11-22, hand check by the agent on the owner's Mac (main at c0e28dc installed, Issues 09 and 10 in): zoned windows only get a border, so Herdr (AW2724HF) and a Chrome window opened by the check (MacBook) were put in zone 1 first. Arrangement A: Herdr (-242,-996,960,996) → border (-244,-998,964,1000); Chrome (0,87,735,803) → border (-2,85,739,807). Arrangement B (AW2724HF main, MacBook at (242,1080), set with displayplacer): Herdr (0,84,960,996) → border (-2,82,964,1000); Chrome (242,1167,735,803) → border (240,1165,739,807). Every border is the window's frame grown by half the 4 pt width, on the window's own display; one border window at a time. Pass 4 of 4. Arrangement A restored; the Chrome window closed.
- 2026-11-23, full regression on the owner's Mac (main at 11c065d installed, arrangement A; smoke setup, desk_check, zones (4 of 5: one run saw the border a moment after focusing a free window), inset, parking, prompts, race (20 of 20) and displays passed; displays failed once in B on the owner's T3 Code window, free and 1712 pt wide on the AW, which comes back 1920 wide after a round trip through the 1470 pt MacBook): Pass. border on the window's own display in A and B, 4/4, and on the AW after a ⌃⌥⌘→ swap.

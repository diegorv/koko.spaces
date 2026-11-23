# 15: A window restored onto another display keeps its width

**What to build:** Found in Issue 14's hand check on the owner's Mac (2026-11-23, see Issue 14's Comments). When koko restores a free window from the MacBook onto the AW2724HF, the window's width is cut so that its right edge stops at the MacBook's right edge in global coordinates. Example: a Chrome window free on the AW2724HF at (100,-900,1500,800) in arrangement A had its right edge at 1600. ⌃⌥⌘→ put it on the MacBook at (261,165,1148,645), the right mapping. ⌃⌥⌘← brought it back at (100,-900,1370,800), right edge 1470, the MacBook's. In arrangement B, a smoke VS Code window (192,84,1567,803) came back (192,84,1520,803), right edge 1712, the MacBook's there. A window whose right edge stays left of that line comes back exact. `scripts/smoke.sh displays` fails on this in some runs. With this Issue, a window restored onto another display gets the whole frame koko asks for, inside that display.

**Blocked by:** none

**Status:** resolved

**Notes:**

- `Sources/KokoPlatform/Accessibility/AccessibilityPlan.swift` applies a frame as `.setSize`, `.setPosition`, `.setSize` (`AccessibilityElement.swift` does the AX calls). The cut looks like macOS constraining the size to the screen the window is on when the size is set: the first `.setSize` runs while the window is still on the MacBook, and the last one may still be constrained there. Reproduce and record each step's result on the real Mac before choosing a fix. Candidates: position first when the target frame is on another display; a further size step after the position settles; a check that re-applies the size when the read-back width differs.
- Only the platform plan should change; the core's frames are already right (the MacBook frame was the exact mapping).
- Issue 13 and Issue 14 rely on this round trip. Their manual criteria (`scripts/smoke.sh displays` 3 of 3) wait on this Issue.
- Multiple displays: arrangement A (AW2724HF above, right edge of the MacBook at 1470) and B (AW2724HF main, MacBook below at (242,1080), right edge 1712). A display to the right of the main one was not tried.

- [x] Test first: a platform test of the plan (or the window system fake) shows that restoring a frame whose right edge lies past the source display's right edge, onto a display that holds it, ends at the full frame. It fails before the change.
- [x] Restores within one display keep their behaviour (the existing Accessibility plan tests pass).
- [x] `docs/spec/displays.md` says a restore onto another display gets the whole frame.
- [x] The typecheck check and the full suite pass.
- [x] **Done in `.scratch/daily-workflow-gaps/issues/20-the-open-hand-checks-of-daily-workflow-gaps.md` (2026-11-23).** Manual check after install (agent on the owner's Mac, recorded in Comments): a free Chrome window opened by the check on the AW2724HF at (100,-900,1500,800) in A, and at (192,84,1567,803) in B, comes back within 2 pt after ⌃⌥⌘→/←, three times each. `scripts/smoke.sh displays` passes 3 runs out of 3, apart from failures caused only by Issue 16's case (an app resizing itself after a restore). Never close T3 Code or Herdr.

## Comments
- 2026-11-23, owner: open it and run it.
- 2026-11-23, deliver (branch issue/15-a-window-restored-onto-another-display-keeps-its-width): a restore reads the window's frame and the displays, so a restore onto another display ends at the whole frame; spec `docs/spec/displays.md` says so. Review fixes (162795f): citations, nested `Trip`, an off-display test pinning the old order. Tests: full suite (swift test) at 162795f exit=0 (303 tests in 40 suites and 875 tests in 73 suites passed); build, lint and AccessibilityPlanTests 9/9 pass. Reviews: round 1 APPROVED, round 2 APPROVED. The manual check after install is still open (owner's Mac).
- 2026-11-23, hand check by the agent on the owner's Mac (main at c3f9757 installed with scripts/install.sh, arrangement A unless said; settings.json and state.json backed up first and restored byte for byte after; the HUD read through Accessibility):
  - A free Chrome window opened by the check in workspace 4 on the AW2724HF, set to (100,-900,1500,800) in A: ⌃⌥⌘→ shows it at (261,165,1148,645) on the MacBook, ⌃⌥⌘← brings it back at exactly (100,-900,1500,800), 3 of 3. In B at (192,84,1567,803): back exact, 3 of 3. Pass.
  - Not done: `scripts/smoke.sh displays` 3 of 3. It needs "Click wallpaper to reveal desktop: Only in Stage Manager", which the agent was not allowed to set. The criterion stays open for that.
- 2026-11-23, Mac session (agent on the owner's Mac, main at 288abe5 installed with scripts/install.sh, arrangement A; settings.json and state.json backed up at 16:07; "Click wallpaper to reveal desktop" set to "Only in Stage Manager" by the owner for displays, race and prompts):
  - Smoke: setup, desk_check, parking (six arrangements, twice), zones and inset (Halves on both displays: the AW2724HF on workspace 4, since workspace 2 is now 52.2 / 47.8) pass. displays: run 1 failed on the smoke's own check ("one new iTerm window opens, or one titled None among them": iTerm restored the owner's old windows when the smoke launched it), then runs 2, 3 and 4 passed in a row. teardown passes.
  - With the steps recorded above, this manual check is met.

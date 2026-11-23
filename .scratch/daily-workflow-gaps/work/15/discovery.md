# Issue 15 discovery

## Reproduced on the owner's Mac (arrangement A, 2026-11-23)

A probe outside the repo ran the restore steps on a new Chrome window, reading the AX frame after each step. MacBook (0,0,1470,956), AW2724HF (-242,-1080,1920,1080). From (261,165,1148,645) on the MacBook to (100,-900,1500,800):

- size, position, size (today's plan), 4 runs: size gives (261,165,1209,724) (cut to the MacBook); position gives (100,-900,1209,724); the last size gives 1500 once and 1370 three times (right edge 1470, the MacBook's). An extra size right after it stays at 1370; one 100 ms later gives 1500 (3 of 3), so it is timing.
- position, size, position, size: 3 of 3 at (100,-900,1500,800); position, size, size also 3 of 3.
- Back from the AW2724HF to (261,165,1148,645): both orders exact, 3 of 3 each. Position first to a frame the MacBook cannot hold (0,33,1470,890) ends at the MacBook's 1470x856, as today.

So a size set while the window is still on the source display keeps the next size cut to that display for a while after the move; positioning first avoids it.

## Plan

1. `Sources/KokoPlatform/Accessibility/AccessibilityPlan.swift:12-17`: `restore(to:from:displays:isEnhancedUserInterfaceOn:)`, with `from` (the window's current frame) defaulting to nil and `displays` (display frames) to `[]`. When the display holding most of `from` and the one holding most of the target differ, the steps are position, size, position, size (the second position covers a position macOS adjusts for the old size, the mirror of AeroSpace's reason for size first); otherwise size, position, size as today. Unknown current frame or a frame on no display: today's order.
2. `Sources/KokoPlatform/Accessibility/AccessibilityElement.swift:47-67`: split the window lookup out of `perform` (`window(_:inApp:)`, plus a `perform` on the found element) so the restore looks the window up once, and read its frame with the existing `frame(of:)` through `try?` (nil on any failure, so a restore fails no more often than today).
3. `Sources/KokoPlatform/Accessibility/AccessibilityWorker+Windows.swift:39-45`: read the current frame and the active displays' bounds (`CGGetActiveDisplayList`, `CGDisplayBounds`: global top-left space, callable on the worker thread) and pass them to the plan.
4. `docs/spec/displays.md` (the mapped-frame section): a restore onto another display gets the whole frame the target display holds.

## Test (prior art: `Tests/KokoPlatformTests/AccessibilityPlanTests.swift`)

A small model of macOS as recorded above, in the test file: a size is cut to the right and bottom edges of the window's display, and once a size is set in a restore a later move does not change that display. Restores from the MacBook onto the AW2724HF in arrangement A ((100,-900,1500,800)) and B ((192,84,1567,803)) end at the full frame; today's plan ends at 1370 and 1520 wide (the Issue's numbers). Also: back onto the MacBook ends exact, and a restore within one display keeps size, position, size. The existing plan tests stay unchanged.

## Risks and defaults

- The model encodes only what the probe saw; the real check is the Issue's manual criterion (agent on the Mac, smoke 3 of 3), not done here.
- Arrangement B and other apps (VS Code) were not probed; the fix does not depend on the arrangement.
- One frame read (two attributes) more per restore. Default taken: accepted.
- A display to the right of the main one: same rule, untested.

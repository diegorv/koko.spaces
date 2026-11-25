# 01: A top inset keeps windows below the bar

**What to build:** the defaults key `barTopInset` (points, default 0, in koko's domain) shrinks every display's visible frame from the top, so zones, drops, build mode and the rescue of a lost window all start below the owner's status bar. Today koko uses the visible frame as macOS reports it (Sources/KokoPlatform/Displays/LiveDisplayProvider.swift:24), which only leaves out the menu bar, so every koko window covers the bar. The value is read once at launch in the composition root (Sources/KokoSpaces/KokoSpacesApp.swift:40) and passed to `LiveDisplayProvider`; the arithmetic is a pure `Frame` function in KokoCore.

**Files:** Sources/KokoCore/Workspace/Frame.swift, Sources/KokoPlatform/Displays/LiveDisplayProvider.swift, Sources/KokoSpaces/KokoSpacesApp.swift, Tests/KokoCoreTests/FrameTests.swift

**Blocked by:** none

**Status:** resolved

**Notes:**

- The key lives in `defaults`, not in a `settings.json`, by ADR-0009's exception to SW-34.
- **Test first.** A table test (SW-20) of the `Frame` function: an inset of 0 changes nothing; an inset of 54 moves the top down by 54 and shortens the height by 54; an inset taller than the frame leaves a zero-height frame at the bottom, never a negative height. Run it and see it fail before the function exists.
- Every core consumer reads `Display.visibleFrame` (Sources/KokoCore/Displays/Display.swift:6), so one change in the provider reaches them all. The park point uses the bottom-right of the visible frame, so a top inset does not move it.
- Three panels read `NSScreen.visibleFrame` directly and do not see the inset (NamePromptController, BuildModePanelController, LiveHUD). That is fine: they float above the bar's band.
- A changed visible frame is a display change at the next launch (Sources/KokoCore/Workspace/WorkspaceState+DisplayChange.swift:1-6). Shown windows on the same main display keep their place until the next switch or arrange; the owner's check in Issue 05 notes it.
- A negative or non-numeric value counts as 0.

**Rules:** SW-14, SW-16, SW-20, SW-41.

- [x] The `Frame` table test fails first, then passes.
- [x] With no key set, every display's frames are unchanged and every existing test passes unchanged.

## Comments

- 2026-11-19, branch `issue/01-top-inset-keeps-windows-below-the-bar`: the defaults key `barTopInset` (read once at launch through `BarTopInset.points(fromDefaultsValue:)`, which takes a number or a numeric string, otherwise 0) is passed to `LiveDisplayProvider`, which shrinks each display's visible frame from the top with `Frame.insetTop(by:)`. The fix round made a string value (what `defaults write ... barTopInset 54` stores) count as points and added BarTopInsetTests.swift. Tests: full `swift test` at b919057 exit 0, 147 tests in 28 suites and 293 tests in 36 suites passed, 0 failures. Reviews: round 1 CHANGES_REQUESTED, round 2 APPROVED (one nit, rejected: a boolean counts as 1 point, harmless).

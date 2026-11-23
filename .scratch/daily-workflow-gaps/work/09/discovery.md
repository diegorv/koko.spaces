# Issue 09 discovery: the focus border sits on the right display

## Reproduced (agent, owner's Mac, arrangement A connected, 2026-11-22)

A standalone panel set up exactly like `FocusBorder`'s (borderless, non-activating, `.floating`):

- From hidden, `setFrame((-244,954,964,1000))` + `orderFrontRegardless()` lands right: CG (-244,-998,964,1000).
- Visible on the MacBook first (Chrome's border), then the same `setFrame` lands at AppKit (-244,0,964,1000) = CG (-244,-44,964,1000): the Issue's frame.
- `NSPanel.constrainFrameRect(_:to:)` with the MacBook screen returns (-244,0,964,1000); with the AW2724HF or nil, the rect unchanged. A subclass returning the rect unchanged lands right in every order.
- Not triggered by a frame wholly inside the AW2724HF (the zone overlay's panel is clipped to its display) nor at `.screenSaver` level (the zone overlay's level). The border's frame straddles: its outer 2 pt reach the MacBook (AppKit y 954..956), so AppKit keeps the visible panel on the MacBook's screen.

The flip is right; AppKit's frame constraint is the bug.

## Files that change

- `Sources/KokoPlatform/ZoneOverlay/FocusBorderPanel.swift` (new): `NSPanel` subclass whose `constrainFrameRect(_:to:)` returns the frame unchanged.
- `Sources/KokoPlatform/ZoneOverlay/FocusBorder.swift:33` builds a `FocusBorderPanel`; `:84-86` the flip plus outset moves into `package nonisolated static func panelFrame(around:width:mainDisplayHeight:)` so a test pins it.
- `Tests/KokoPlatformTests/FocusBorderTests.swift` (new).
- `docs/spec/focus-border.md` (Multiple displays: Coordinates; Open points: the panel has no test), `docs/spec/displays.md:35-37` (evidence) and `:286` (status line).

## Plan

1. Refactor: extract `panelFrame`, add `FocusBorderPanel` with no override; test the fixture-A frames (MacBook's Chrome, AW2724HF's Spotify) through `panelFrame` → verify: passes.
2. Test: `FocusBorderPanel().constrainFrameRect(spotifyPanelFrame, to: NSScreen.screens.first)` keeps the frame → verify: fails today (gives y 0).
3. Override `constrainFrameRect` → verify: the test passes; targeted checks.
4. Docs.

## Prior-art tests

`ZoneOverlayTests` (fixture A frames via `OwnerDisplays.arrangementA`), `PanelPlacementTests` (AppKit-space expectations).

## Risks and defaults

- The constraint test needs a real screen: it constrains to `NSScreen.screens.first` (fails today on any main screen shorter than 1954 pt; that is every Mac display at its normal origin). No screen (headless) fails `#require`; this project has no headless CI.
- No clipping at the display edge (spec "Not covered"): the outer 2 pt of a border on the AW2724HF's bottom edge may still show along the MacBook's top edge. Default taken: keep it, the manual check records it.
- The zone overlay is left as is: clipped to one display and at `.screenSaver`, it was not constrained in the repro.
- Manual check after install (A and B) is not this step's: arrangement B needs the owner to change the arrangement.

# Issue 01 discovery: a top inset keeps windows below the bar

## Files that change

- `Sources/KokoCore/Workspace/Frame.swift:25`: add a pure `insetTop(by:) -> Frame`.
- `Sources/KokoPlatform/Displays/LiveDisplayProvider.swift:9,24`: `init(topInset: Double = 0)`; apply `insetTop(by:)` to the flipped visible frame. `frame` stays as reported.
- `Sources/KokoSpaces/KokoSpacesApp.swift:40`: read `barTopInset` once from koko's domain and pass it to `LiveDisplayProvider(topInset:)`.
- `Tests/KokoCoreTests/FrameTests.swift` (new): the table test.

## Plan

1. Write `FrameTests` with `@Test(arguments:)` rows: inset 0 → unchanged; 54 → y + 54, height - 54; taller than the frame → y at the bottom, height 0; negative → unchanged. Run it, see it fail to compile (no function).
2. Add `Frame.insetTop(by:)`: `let top = min(max(inset, 0), height)`, then `y + top`, `height - top`. x and width unchanged.
3. Wire the provider and the composition root.

## Prior art

- Table and sentence-name style: `Tests/KokoCoreTests/ZoneGapTests.swift`.
- Reading another domain: `Sources/KokoPlatform/NativeTiling/WindowManagerDefaults.swift` uses `CFPreferencesCopyAppValue`. The composition root does the same with `KokoSpacesMain.bundleID`, so the value comes from `dev.diegorv.koko-spaces` whether the app runs bundled or from `swift run`.

## Defaults taken

- Non-numeric value: read as `NSNumber`; anything else (string, missing) counts as 0. A negative number is clamped to 0 inside `insetTop(by:)`, so the pure function owns the rule and the table covers it.
- No new seam for the defaults read: it is one line in the composition root, verified by the owner in Issue 05 (SW-24).

## Risks

- None for existing tests: the default is 0, and `insetTop(by: 0)` returns the frame unchanged, so `LiveDisplayProvider()` behaves exactly as before.
- The park point reads the bottom-right of the visible frame, which the inset does not move.

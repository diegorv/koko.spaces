# Issue 04 discovery: a resize grabbed just outside the window's edge is that window's

Builds on `work/02` (the divider drop rule); the core reducer does not change.

## Files that change

- `Sources/KokoCore/Drag/DragTuning.swift:21-35`: new `resizeMargin` (6 points) in `standard`.
- `Sources/KokoCore/Drag/WindowUnderCursor.swift:8-10`: new `windowsNearCursor(_:in:margin:)` next to `windowUnderCursor`; doc comment says how a grab outside the edge resolves.
- `Sources/KokoPlatform/Pointer/PointerService.swift:50-51, 147-177`: at mouse-down keep the candidates (with their mouse-down bounds) and the grabbed window's mouse-down bounds; `grabbedFrame` may switch the grab; type doc comment updated.
- `Tests/KokoCoreTests/WindowUnderCursorTests.swift`, `Tests/KokoPlatformTests/EnginePointerTests.swift`.

## Plan

1. Tests first: the table test of the candidates function, then the four Engine tests; see them fail.
2. `windowsNearCursor`: `filter { layer == 0 && bounds.rect.insetBy(dx: -margin, dy: -margin).contains(point) }`.
3. PointerService: `.down` stores `candidates` and the down location. On `.dragged`/`.up`, `grabbedFrame` reads the list when something is grabbed or candidates are pending. If the grabbed window's size is within `sizeTolerance` of its mouse-down size (or nothing is grabbed), the first candidate whose listed size differs from its mouse-down size by more than the tolerance becomes `grabbed`; the service sends `.down(location: downLocation, window: candidate-as-at-mouse-down)` before the event being handled. Candidates are cleared after a switch (at most once per drag), at mouse-up and on `stop()`.
4. Doc comments (story 44).

## Prior-art tests

- `WindowUnderCursorTests` (table of points over a fixed list).
- `EnginePointerTests` (fake mouse tap and window list); snaps into Halves zones through `engine.process(.pointer(...))` as `EngineDispatchTests.dropTerminal11OnTheRightHalf`, then `waitForEffects()` so the fake windows sit at their zone frames.

## Defaults taken

- ⇧ after a switch: the core's `.down` re-arms with ⇧ up (PointerEvent doc), so when the last ⇧ reading delivered to the core is down, the service sends `.shiftChanged(isShiftDown: true)` right after the switch's `.down`. Without it the ⇧ test cannot hold. It tracks the reading delivered, not the last one queued, so order is kept (SW-7).
- The grabbed window itself is among the candidates but never qualifies (its size is unchanged by the switch condition).
- With nothing grabbed and no candidates, drags read no window list (as today).
- A dragged event skipped because a newer one is queued does not check for a switch; the newer one does.

## Risks

- Resize margin 6 is the Issue's figure for macOS's outside resize area; real feel is the owner's check.
- A candidate that an app resizes by itself during someone else's drag would be taken; out of scope (resizes not from a drag).

# Issue 16 discovery: moving a zone divider works on any display

Base: main at c21b84f (Issue 14 merged, 15 blocked). Same shape as `work/13` (a main-only read becomes "the display of the window / under the cursor"); only what differs is listed.

## Files that change

- `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift`: `drop()` :95-99 loses the `window.display == main.id` guard and passes `own` (the grabbed window's display, already looked up at :72) to `moveDividers`; `let main = mainDisplay` at :70 goes with it (its only use). `moveDividers` :118-168 takes `on display: Display` and uses its `visibleFrame` at :126 and :157; doc comments at :42-58 and :107-117 lose "main display" / "until Issue 16". Restores already skip left-alone and not-shown windows (:161-162) and only touch the owner workspace's members.
- `docs/spec/zone-resize.md` :3, :13 evidence, :88, :155 (Not covered), :157-164 (Multiple displays), :186 (Open points).
- `.scratch/.../issues/16-...md` Comments: replaced test, owner decision 2.

## Tests (test first)

- `ZoneResizeTests`: helpers move onto a nested `Desk` (displays + the display under test, `CustomTestStringConvertible`); `@Test(arguments: desks)` for Halves 62 %, 49 % magnet, Quarters top row, Priority, stacked top edge, left-alone, both corner cases, outer edge, ⇧. Desks: `Fixtures.mainDisplay` alone, and the AW2724HF of `Fixtures.arrangementA` (windows launched on it, focus clicked there before build mode). Dropped frames written as fractions of that display's visibleFrame. The placed-from-AW and other-workspace cases stay on the main desk.
- New in `ZoneResizeTests`: seam case (Quarters on the AW, top-left bottom edge dropped at y=50 on the MacBook; MacBook workspace with Notes unchanged); MacBook-snapped workspace switched onto the AW (`.newWorkspace` on the MacBook, focus AW, `.switchTo(1)`) and resized there.
- `MainDisplayReadsTests` "a resize by an edge of a zoned window on the AW2724HF records a free placement, and on the MacBook moves the divider": AW half now expects the divider at 1100/1920 and one restore inside the AW's visibleFrame; renamed to "...moves the divider on the AW2724HF and on the MacBook"; struct doc comment updated.
- `DisplayChangeTests`: divider moved on the AW in arrangement A, lid close (`Fixtures.lidClosed`) → seeded layout keeps it, lid open → configuration A's layout keeps it.
- `EnginePointerTests`: arrangement A, Notes and Terminal snapped into the AW's halves, Mail on the MacBook; a resize of Notes emits restores inside the AW's visibleFrame only. Prior art: the existing two-display snap test in the same file.

## Defaults taken

- The Issue's test name for Issue 09 differs from the one in the tree; the tree's name is the one replaced.
- `drop()` no longer needs a main display at all (it was only used for the divider guard).

## Risks

- Random-sequence guard counters may change (resizes on the AW now move dividers); checked at deliver.
- Hand check on the AW2724HF is the owner's; not run here.

# Issue 16 discovery

Repeats Issue 14's pattern (`work/14/discovery.md`): same seam, `refresh` and `followMove` in `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift`. Only the answer to koko's restore changes.

## Today

`refresh` (`WorkspaceState+Observed.swift:445-459`): the first sighting after koko's restore landed (`TrackedWindow.unansweredRestore != nil`) is `isAnswerToKoko` and never moves the placement. A later frame other than the one seen last follows (`followMove`, `:487-495`). T3 Code widens itself before the first sighting, so its 1920 is the answer, seen again as the frame seen last, and never kept.

## Plan

1. In `refresh`, keep the frame of the restore being answered (`unansweredRestore`) instead of a Bool. The answer follows too when it differs from that frame, through the same guards as another app's move (not left alone, button up, settled, crossings allowed, koko's drag not holding it, not `barMovedFrom`), and `followMove`'s (free, shown workspace, not show all).
2. Only when the free placement is centred on the window's own display: koko asked for that placement as it is. A placement centred on another display was mapped onto this one (Issue 13), and macOS's clamped answer there must stay koko's, so ⌃⌥⌘← puts the window back at its frame. `followMove` takes the window's `Display` and an `answering` frame (nil for another app's move) and checks the placement's centre for an answer.
3. "Settled": no timing in the core. The first answer that differs is kept, and every later frame that differs from the one seen last already follows (Issue 14), so the last frame the app settles on wins. Nothing restores in response, so a fighting app causes no loop: koko restores once per restore event, as today.
4. Tests in `Tests/KokoCoreTests/OtherAppMovesTests.swift`: (a) test first: switch back, the answer is another size, switch away and back restores it at that size; (b) an answer equal to koko's frame changes nothing (placement and the next restore stay); (c) a zoned window answering with another size goes back to its zone; (d) an answer then a later resize keeps the later one. The existing test "the first frame seen after koko's own restore is koko's, even when it differs, and stays koko's" asserts the rule this Issue's owner decision replaces; it becomes test (a). The ⌃⌥⌘→ clamped-answer test (mapped) and the below-bar test stay as they are.
5. Specs: `docs/spec/zones-drag-and-snap.md` (the Issue 14 section and the known limitation at :204) and `docs/spec/displays.md` (:61, :149): a free window keeps the frame its app settles on after koko's restore on the display its placement is on; a mapped answer stays koko's.

## Prior-art tests

`OtherAppMovesTests.twoWorkspaces`, `workspace1Shown`, `switchAwayAndBack`, `restored`; `twoDisplays`/`onTwoDisplays` (fixture A) for the answer on the AW2724HF side.

## Risks

- macOS clamping a restore on the window's own display (a placement larger than its display) is now kept. It is what the window shows; harmless.
- An answer from a platform bug (Issue 15's cut) would be kept. Issue 15 fixed the cut in the platform; nothing here tells the two apart.
- Another app moving the window before the first sighting after koko's restore is now kept (the known limitation in the spec reverses for that case).
- The observation stream of T3 Code and VS Code on the real Mac was not looked at: the plan does not depend on when the app settles (point 3). The manual check after install is left to the owner's Mac.

## Defaults taken

- A mapped answer (placement centred on another display) stays koko's, as Issue 13 needs; on the display that holds the placement the answer is kept. "Either display" holds per display.
- An answer equal to the frame seen before the restore is kept like any other answer that differs from koko's frame.

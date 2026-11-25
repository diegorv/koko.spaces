# 01: A border around the focused zoned window

**What to build:** koko draws a border around the focused window while it is a shown member of the active workspace placed in a zone ([spec](../spec.md)). Three parts:

- **The state knows the focused window.** `activate(pid:focusedWindow:)` (Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:17) marks a tracked window focused but does nothing for an untracked one, and `lastFocused` keeps the last member, so neither says what has focus now. Add a focused-window field to `WorkspaceState`, set by `activate` to the tracked window that ends up focused (each branch's `markFocused` target) and to nil when the focused window is untracked or there is none. It is runtime only, like `drag`: check how `drag` is kept out of `state.json` and do the same, with no schema change.
- **A pure model.** `FocusBorderModel(state)` in Sources/KokoCore/Drag/, next to `ZoneOverlayModel`: the frame to outline, or nil. Non-nil only when the drag is idle, the desk view is `.normal`, and the focused window is shown, not left alone, a member of the active workspace, and placed `.zone` in the current configuration. The frame is the window's `.shown(frame:)`.
- **The panel.** `FocusBorder` in Sources/KokoPlatform/ZoneOverlay/, a `Service` built like `ZoneOverlay` (an `Observations` loop over the model, stopped on `stop()`), with the prototype's panel: `.floating` level, click-through, non-activating, corner radius 12, the frame grown by half the border width on every side, shown and hidden at once with no fade. Wired in the composition root (Sources/KokoSpaces/KokoSpacesApp.swift) next to `zoneOverlay`.

Two defaults keys in koko's domain, read once at launch like `barTopInset` (ADR-0009's exception to SW-34), each parsed by a pure function in KokoCore (Sources/KokoCore/Displays/FocusBorderSettings.swift, next to BarTopInset.swift):

- `focusBorderColor`: a `#RRGGBB` or `#RRGGBBAA` string. With no key set, or a value that does not parse, there is no border.
- `focusBorderWidth`: points, a number or a numeric string (what `defaults write ... focusBorderWidth 6` stores), as `BarTopInset.points(fromDefaultsValue:)` takes it. With no key set, a value of 0 or less, or one that does not parse, the width is 4.

**Files:** Sources/KokoCore/Workspace/WorkspaceState.swift, Sources/KokoCore/Workspace/WorkspaceState+Activated.swift, Sources/KokoCore/Drag/FocusBorderModel.swift, Sources/KokoCore/Displays/FocusBorderSettings.swift, Sources/KokoPlatform/ZoneOverlay/FocusBorder.swift, Sources/KokoSpaces/KokoSpacesApp.swift, Tests/KokoCoreTests/

**Blocked by:** none

**Status:** resolved

**Notes:**

- **Test first**, in KokoCore with a fake state:
  - `activate` with a tracked shown window sets the focused window; with an untracked window, or nil, clears it; branch 2 (a parked window with a shown sibling) sets the sibling.
  - `FocusBorderModel`: a focused zoned member gives its shown frame; a free member, a member of another workspace, a left-alone or parked window, a drag that is not idle, build mode and show all give nil.
  - The colour parser: `#RRGGBB`, `#RRGGBBAA`, lowercase, missing `#`, garbage and a non-string value.
  - The width parser: a number, a numeric string, 0, a negative value, garbage and no value.

  Run them and see them fail before the change.
- The prototype's whole diff is the reference for the panel: `git show 45906f4`. Do not copy its polling or its per-zone colour.
- Two existing tests in Tests/KokoCoreTests/ActivatedTests.swift pin the old behaviour and are updated, with the owner's approval of 2026-11-19, by adding the focused-window field to what they expect, never by dropping a check:
  - `activated for a shown member only makes it its workspace's most recently focused member` (:66): `expected` also has the focused window set to the newly activated window.
  - `activated for a window koko does not track changes nothing` (:84-100): `before` with the focused window cleared is what the state must equal; rename the test to say it changes nothing but the focused window.

  Any other existing test that fails: stop and ask.
- The border follows a moved window only through the state: a restore sets `.shown(frame:)` at once, so the border may arrive a moment before the window. The prototype showed this was fine.

- [x] The tests fail first, then pass; every other existing test passes unchanged.
- [x] With `focusBorderColor` set, the focused zoned window has a border in that colour, `focusBorderWidth` points wide (4 when unset); a free window, Spotlight and an untracked window have none.
- [x] With no key set, nothing is drawn.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-19, branch `issue/01-border-around-the-focused-zoned-window`: the Engine records the focused window on activate; `FocusBorderModel` gives the frame of the focused zoned window; `focusBorderColor` and `focusBorderWidth` (4 when unset) are parsed from the defaults; a platform panel draws the border and follows `engine.state`. Fixes after review: a focused window change alone does not write the runtime state, and a relaunch starts with no focused window. Full suite at 0b85300: 331 tests in 42 suites passed, exit 0. Reviews: round 1 CHANGES_REQUESTED, round 2 APPROVED. Open for the owner: whether activating a parked, left-alone member of the active workspace should make it the focused window (review-2.md, Resolution). Checking the border on screen is the owner's job (SW-24).

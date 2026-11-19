# Discovery: Issue 01, a border around the focused zoned window

## Files that change

- `Sources/KokoCore/Workspace/WorkspaceState.swift:20-31`: add `package var focusedWindow: WindowKey? = nil`, transient like `namePrompt`. The `CodingKeys` enum (:57-60) lists the persisted properties, so leaving it out keeps it out of `state.json`; update the comment above it (:54-56).
- `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:17-39`: untracked or nil window sets `focusedWindow = nil`; branch 1 sets the window, branch 2 the sibling, branch 3 (`bringIntoActiveWorkspace`) and branch 4 the window. Done next to each `markFocused` call.
- New `Sources/KokoCore/Drag/FocusBorderModel.swift`: `FocusBorderModel(state)` with `frame: Frame?`.
- New `Sources/KokoCore/Displays/FocusBorderSettings.swift`: `color(fromDefaultsValue:) -> Color?` (a nested RGBA value in 0...1) and `width(fromDefaultsValue:) -> Double`.
- New `Sources/KokoPlatform/ZoneOverlay/FocusBorder.swift`: the `Service`, panel from the prototype (`git show 45906f4`), driven by an `Observations` loop like `ZoneOverlay.swift:47-57`.
- `Sources/KokoSpaces/KokoSpacesApp.swift:38-55`: read both keys next to `barTopInset`; build `FocusBorder` only when the colour parses, add it to `services`, set its `engine`.

## Plan (test first)

1. `ActivatedTests`: new cases (tracked shown sets it, untracked/nil clears it, branch 2 sets the sibling, branches 3 and 4 set the window); update the two pinned tests as the Issue says. See them fail, then change `activate`.
2. `RuntimeStateCodecTests`: `focusedWindow` is not in the JSON and decodes as nil.
3. `FocusBorderModelTests`: zoned member gives its frame; free, other workspace, left alone, parked, armed/moving drag, build mode, show all give nil.
4. `FocusBorderSettingsTests`: table tests for both parsers, shaped like `BarTopInsetTests`.
5. `FocusBorder` + wiring; typecheck and lint.

## Prior art

- `Tests/KokoCoreTests/ZoneOverlayModelTests.swift` (model from a fixture state, direct `.zone` placement as in `SwitchTests.swift:52-57`).
- `Tests/KokoCoreTests/BarTopInsetTests.swift` (defaults-value table).
- `RuntimeStateCodecTests.swift:153` (transient fields absent from the JSON).

## Defaults taken

- A parked member of the active workspace (left alone, the `guard ... else { return [] }` at :33-35) has no `markFocused` target; `focusedWindow` is left as it is, so the existing "changes nothing" test (ActivatedTests:183) passes unchanged. The model gives nil for a parked window anyway.
- Colour without `#` (`"FF0000"`) does not parse: the format is `#RRGGBB` / `#RRGGBBAA`. Lowercase hex parses. NaN/infinite width counts as unparsable (4).
- No other event touches `focusedWindow`: a switch's `.focus` effect comes back as `activated`; a closed window's dangling key finds no tracked window, so no border.

## Risks

- Drawing (colour, width, Spotlight, untracked windows) is verified by hand (SW-24), not by tests.
- `Observations` fires on every state change; the panel redraws only when the model changes.

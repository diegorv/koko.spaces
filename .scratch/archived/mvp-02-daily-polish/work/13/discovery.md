# Issue 13 discovery

Extends Issue 12's Settings window (`work/12`) and Issue 10's settings writes (`Engine+Templates.swift`). Only the differences are listed.

## Files that change

- `Sources/KokoCore/Displays/FocusBorderSettings.swift`: a `Style` (colour, width), the border's look; `isValidWidth(_:)` (finite and positive), the rule `width(fromDefaultsValue:)` at :41-45 already applies, so the field and the parser share it.
- `Sources/KokoCore/Settings/UserSettings.swift`: `focusBorder: FocusBorderSettings.Style?`, nil without a colour ("no colour, no border").
- `Sources/KokoPlatform/Engine/Engine+Settings.swift` (new): `setFocusBorderColor(_:)`, `setFocusBorderWidth(_:)` (refuses a width `isValidWidth` refuses), `setBarTopInset(_:)` (refuses a negative or non-finite value); `writeSettings()` moves here from `Engine+Templates.swift:69-77`, unchanged.
- `Sources/KokoPlatform/ZoneOverlay/FocusBorder.swift:22-62`: built without a colour; observes `(FocusBorderModel, engine.settings.focusBorder)` and restyles the layer when the style changes, hides the panel when the style is nil.
- `Sources/KokoSpaces/KokoSpacesApp.swift:45-51,65,82-84`: the border is always a service; the Settings window controller takes the Engine.
- `Sources/KokoSpaces/SettingsWindowController.swift`, `SettingsWindowView.swift`: a Focus border section (on/off toggle, colour picker with opacity, width field) and a Bar top inset field with "Applies after koko relaunches." beside it.
- `Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift`: the new titles and the note, and the colour turning the border on.
- `GLOSSARY.md:253`: the Settings window entry names the border and the inset.

## Plan

1. Test first (SW-20) `Tests/KokoCoreTests/UserSettingsTests.swift`: a colour and a width yield the style; a new width or colour yields the new style; clearing the colour yields nil. `FocusBorderSettingsTests`: `isValidWidth` table. Implement; commit.
2. Test first `Tests/KokoPlatformTests/EngineSettingsTests.swift` (copy `EngineTemplatesTests.launchedEngine`): each setter changes `engine.settings` and writes it; a refused width or inset changes and writes nothing. Implement; commit. (A planned test that the inset leaves the displays' visible frames as they were was dropped in deliver: the setter only touches `settings`, and the inset is applied in `LiveDisplayProvider`, which the Engine tests replace with a fake, so the test could not fail.)
3. `SettingsWindowModelTests`: the titles and the relaunch note. Commit with 4.
4. App: FocusBorder live style, root wiring, window section; glossary. Targeted checks; commit.

## Defaults taken

- The parser does not clamp the width: it refuses anything not finite and positive (then 4). The field takes the same rule, no upper bound; a refused value is not saved.
- The inset field refuses a negative or non-finite value (a negative inset is clamped to 0 by `Frame.insetTop` anyway).
- The border is always a service; without a colour its panel never shows. That is the "remove" of the Note without rebuilding the Engine's service list, which is fixed at init.
- Turning the border on picks the system blue `#0A84FF`; the colour picker supports opacity, as `#RRGGBBAA` does.
- Every colour-picker change writes `settings.json` (chained writes, the file ends with the last one).
- Multi-display: the border is one panel outlining the focused window, as before; nothing display-specific changes. Untested on several displays.

## Risks

- Whether a refused width typed in the field reverts its text is a hand check (SW-24), as are the live redraw and the relaunch gap.

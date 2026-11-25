# Issue 08 discovery

The codec repeats `RuntimeStateCodec` (`Sources/KokoCore/RuntimeState/RuntimeStateCodec.swift`) and the file repeats `LiveRuntimeStateFile` (`Sources/KokoPlatform/RuntimeState/LiveRuntimeStateFile.swift`). Only the differences are listed.

## Files that change

- `Sources/KokoCore/Settings/Settings.swift` (new): `struct Settings: Equatable, Sendable` with `focusBorderColor: FocusBorderSettings.Color?` (nil = no border), `focusBorderWidth` (4), `barTopInset` (0). `init(defaultsFocusBorderColor:defaultsFocusBorderWidth:defaultsBarTopInset:)` is the pure copy from the three raw defaults values, through the existing `FocusBorderSettings.color/width` and `BarTopInset.points` parsers (unchanged rules).
- `Sources/KokoCore/Settings/Settings+Codable.swift` (new): flat keys named like the defaults keys, plus `schemaVersion`; the colour as a `#RRGGBB` (opaque) or `#RRGGBBAA` string; `decodeIfPresent` with the built-in values for every field. Later Issues (09 templates, 11 hotkeys) add fields here.
- `Sources/KokoCore/Settings/SettingsCodec.swift`, `SettingsError.swift` (new): encode pretty/sorted, decode version first, empty `migrations`, same shape as `RuntimeStateCodec`.
- `Sources/KokoPlatform/Settings/LiveSettingsFile.swift` (new): `settings.json` next to `state.json`; `load(readingDefaults:) -> Settings`. No file: copy the three keys, write the file atomically (SW-33). Undecodable: move to `settings.json.bad`, write the built-in settings. Decoded: the keys are not read.
- `Sources/KokoSpaces/KokoSpacesApp.swift:39-51`: read border and inset from `LiveSettingsFile.load` instead of `CFPreferencesCopyAppValue` per key.
- `Sources/KokoCore/Displays/FocusBorderSettings.swift:3-4`, `BarTopInset.swift:3`: doc comments (now the first-launch copy).
- `docs/adr/0009-bar-bridge-before-the-cli.md`: the inset has moved to `settings.json`.

## Plan

1. Discovery; commit.
2. Test first `Tests/KokoCoreTests/SettingsCodecTests.swift` and `SettingsTests.swift`: round trip (with and without colour), built-in defaults, missing fields decode to defaults, colour written as hex, unsupported versions, migrations applied, defaults copy rows. Fail, implement core, commit.
3. Test first `Tests/KokoPlatformTests/LiveSettingsFileTests.swift` (real temp folder, like `LiveRuntimeStateFileTests`): url; missing file + defaults values -> those values and the file written; missing file without defaults -> built-ins; corrupt -> `.bad` + built-ins, keys not read; existing file -> keys not read. Implement, commit.
4. Wire the composition root, update ADR-0009 and comments; targeted checks; commit.

## Prior-art tests

`RuntimeStateCodecTests` (version rows, migrations), `LiveRuntimeStateFileTests` (temp folder), `FocusBorderSettingsTests`/`BarTopInsetTests` (parsing rows stay as they are).

## Defaults taken

- A corrupt file is replaced by the built-in settings (not a fresh copy of the keys), so the keys are never read once a file has existed.
- A hand-edited bad colour string decodes as no border and a non-positive width as 4, like the defaults keys; neither sends the whole file to `.bad`.
- `load` is synchronous in the composition root's `init`, like the `CFPreferences` reads it replaces (the values are needed to build the display provider and the border); one small file at launch.
- `docs/spec/` (as-built snapshot) not edited, as in earlier MVP 02 Issues.
- Multi-display: the inset applies to every display as before; nothing display-specific changes.

## Risks

- The owner's existing keys are copied on the first launch of this build; a later `defaults write` then has no effect. `scripts/smoke/zones.py` only assumes a border colour is set (its docstring), which now means set in `settings.json`. The real launch is checked by hand only (SW-24).

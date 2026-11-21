# Issue 19 discovery

Builds on Issue 09 (`work/09`): its `save` keeps the file's values and takes only the templates. This Issue makes the fields taken from koko depend on the change.

## Files that change

- `Sources/KokoPlatform/Settings/SettingsField.swift` (new): `enum SettingsField` (`focusBorderColor`, `focusBorderWidth`, `barTopInset`, `templates`, `hotkeys`), and `UserSettings.take(_ fields:, from:)` copying those fields.
- `Sources/KokoPlatform/Settings/LiveSettingsFile.swift:77-90`: `save(_ settings:, fields:)` applies `onDisk.take(fields, from: settings)` in place of `onDisk.templates = settings.templates`. An unreadable or undecodable file still gets `settings` whole.
- `Sources/KokoPlatform/Engine/Engine.swift:102`, `:145`: `saveSettings` becomes `(UserSettings, Set<SettingsField>) async -> Void`.
- `Sources/KokoPlatform/Engine/Engine+Settings.swift:4-64`: `writeSettings(_ fields:)`; colour → `[.focusBorderColor]`, width → `[.focusBorderWidth]`, inset → `[.barTopInset]`, hotkeys → `[.hotkeys]`, Restore defaults → every field but `.templates`.
- `Sources/KokoPlatform/Engine/Engine+Templates.swift:21`, `:48`, `:66`: `writeSettings([.templates])`.
- `Sources/KokoSpaces/KokoSpacesApp.swift:57`: the closure passes the fields on (outside the Issue's Files, forced by the signature).

## Plan

1. Discovery; commit.
2. Test first, `LiveSettingsFileTests`: each field written alone lands in the file, and a hand edit to the other fields made after launch survives (`@Test(arguments:)` over the Settings window's changes, SW-20); Restore defaults keeps hand-edited templates; a template save keeps a hand-edited border. Implement `SettingsField` and `save(_:fields:)`; commit.
3. Test first, `EngineSettingsTests`: an Engine wired to a real `LiveSettingsFile` in a temp folder; with a hand edit made after launch, each setter (width, colour, off, inset, hotkeys, Restore defaults) leaves the new value in the file and the hand edit to the other fields. Existing fake-save tests also check the fields handed over. Implement the Engine side and app wiring; commit.
4. Targeted checks; commit.

## Prior-art tests

`LiveSettingsFileTests."a hand edit made after launch survives saving a template"` (temp folder, write after load, save, decode), `EngineSettingsTests` (Engine with fakes and a recorded save), `EngineTemplatesTests` (its save closure changes shape only).

## Defaults taken

- The shape is a set of fields rather than a closure: Equatable, so the Engine tests can assert what each change writes, and Sendable without capture rules.
- Hotkeys are one field: recording one hotkey writes the whole set koko holds, so a hand edit to another hotkey since launch is overwritten. A set is used or refused whole (send-and-hotkeys spec), so writing it whole keeps the file's set usable.
- Restore defaults writes colour (removed), width, inset and hotkeys; the templates on disk stay.
- The as-built spec (`docs/spec/persistence-and-recovery.md:155`, `:193`, `:225`, `focus-border.md:27`, `:163`, `:191`, `send-and-hotkeys.md:58`, `:202`, `:243`) describes the bug as a divergence; it is outside the Issue's Files and left for the spec update.
- Multi-display: not involved; the settings hold nothing per display.

## Risks

- Writes are queued; each snapshot is taken at the call, so the last field value wins as before.
- The manual check (relaunch shows the new values) is a hand check on the real Mac (SW-24), not run here.

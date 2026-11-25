# Issue 14 discovery

Extends Issue 13's Settings window and setters (`work/13`: `Engine+Settings.swift`, `SettingsWindowModel`) and Issue 11's hotkeys (`work/11`: `HotkeySettings`, `HotkeyService`). Only the differences are listed.

## Files that change

- `Sources/KokoCore/Hotkeys/HotkeyRow.swift` (new): one case per Settings row (switch, send, new workspace, build mode, show all, back, cycle), its title, its combinations in a `HotkeySettings`, and `recording(_:in:)`, the pure recorder logic returning `HotkeyRecording` (new): accepted settings, a refusal message, or cancelled (Esc alone). A family keeps only the pressed modifiers; a collision names the row that holds the combination.
- `Sources/KokoCore/Hotkeys/KeyCombination.swift:40-43`: `Modifiers.symbols`, so a family row shows "⌃⌥⌘ 1–9".
- `Sources/KokoCore/Settings/UserSettings.swift`: `withDefaultsRestored`: built-in hotkeys, border and inset; templates kept.
- `Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift`: hotkey rows (title, shortcut text, unavailable) from the hotkeys and `HotkeyService.unavailable`; Restore defaults and recording strings.
- `Sources/KokoPlatform/Hotkeys/Hotkey.swift:29-50`: the inverse of the key-code table (`keys`), and `init(keyCode:eventFlags:)` from an `NSEvent`'s key code and modifier flags.
- `Sources/KokoPlatform/Hotkeys/HotkeyService.swift:28-97`: the bindings are read from `engine.settings.hotkeys`, no longer fixed at init; one observed `(bindings, isBuilding, isRecording)` value drives one idempotent `apply`, used by `start()` and by the watcher, so a change re-registers through the same unregister/register path as a grant. While recording, every binding (Esc too) is unregistered; `unavailable` is kept until recording ends.
- `Sources/KokoPlatform/Engine/Engine.swift:45`, `Engine+Settings.swift`: `isRecordingHotkey`, `beginHotkeyRecording()`, `endHotkeyRecording()`, `setHotkeys(_:)` (refuses a set with a `problem`), `restoreDefaults()`.
- `Sources/KokoSpaces/HotkeyRecorder.swift` (new): an `NSEvent` local key-down monitor that swallows presses while a row records.
- `Sources/KokoSpaces/SettingsWindowView.swift`, `SettingsWindowController.swift`, `KokoSpacesApp.swift:41-42,73-75`: the Hotkeys section, the refusal message, Restore defaults behind an alert; the controller takes the `HotkeyService`.
- `GLOSSARY.md:241-242,253-254`: bindings table and Settings window entries.

## Plan

1. Test first (SW-20) `Tests/KokoCoreTests/HotkeyRowTests.swift`: a recorded combination becomes the row's binding; a family change moves all nine; a duplicate is refused naming its holder (single/single, single/family digit, family/family); no modifier, an unbindable key and no key refused; Esc cancels; recording the row's own combination is accepted. `UserSettingsTests`: restore defaults yields today's table, border and inset, templates kept. `SettingsWindowModelTests`: rows and unavailable. Implement; commit.
2. `Tests/KokoPlatformTests/HotkeyTests.swift`: every bindable key round-trips through `keys`; event flags map. Implement; commit.
3. Test first `EngineHotkeyTests` (fake registry): new hotkeys re-register without a relaunch; recording unregisters everything and ending it registers again; restore defaults registers today's table. `EngineSettingsTests`: `setHotkeys` writes, an invalid set writes nothing, restore defaults writes. Implement; commit.
4. App: recorder, section, Restore defaults, wiring; glossary. Targeted checks; commit.

## Defaults taken

- A family row records any key with its modifiers and keeps only the modifiers (digits 1–9 stay).
- A refused or cancelled press ends recording; the message stays on its row until the next recording.
- Recording stops when any window resigns key (closing the window does), so koko's hotkeys never stay off.
- Restore defaults keeps your templates and launch at login; the border goes back to off (no colour).
- Multi-display: hotkeys are system-wide; nothing display-specific. Untested on several displays.

## Risks

- The recorder, the alert and live re-registration with Carbon are hand checks (SW-24). Key codes stay US positions (work/11).

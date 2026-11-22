# 06 discovery: a hotkey puts the focused window in a zone

The Issue's Notes already name every file and line; they still match main at 7dec7f1.

## Files that change

- `Sources/KokoCore/Events/Event.swift:28-31`: `case putFrontWindowInZone(Int)` after `cycleZone`.
- `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:56-59`: dispatch to `putFrontWindowInZone(number)`.
- New `Sources/KokoCore/Workspace/WorkspaceState+Zone.swift`: `putFrontWindowInZone(_:)` and the shared `snap(_:member:ofWorkspaceAt:to:on:)`.
- `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:84-93`: `drop()` calls `snap` after `cross`.
- `Sources/KokoCore/Hotkeys/KeyCombination.swift:39-46`: `functionKeys` (U+F704…U+F70C), `name` prints F1–F9.
- `Sources/KokoCore/Hotkeys/HotkeySettings.swift`: `zoneModifiers` (default ⌃⌥⌘), nine zone bindings after the sends, `problem` checks the key per binding (function key only on a zone binding).
- `Sources/KokoCore/Hotkeys/HotkeySettings+Codable.swift`: `zoneModifiers` key, `decodeIfPresent`, written after `sendModifiers`.
- `Sources/KokoCore/Hotkeys/HotkeyRow.swift`: `zoneFamily` after `sendFamily`, "Put window in zone".
- `Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift:48-49, 74-79`: "⌃⌥⌘ F1–F9" shortcut, new note.
- `Sources/KokoPlatform/Hotkeys/Hotkey.swift:31-41, 66-67`: F1–F9 Carbon codes, doc comments.
- Tests: new `PutInZoneTests`; `HotkeySettingsTests`, `HotkeyBindingTests`, `HotkeyRowTests`, `SettingsCodecTests`, `SettingsWindowModelTests`, `HotkeyTests`, `EngineHotkeyTests`, `RandomEvents`, `RandomSequenceTests` (two exhaustive switches at :216 and :353).
- Docs: `docs/spec/send-and-hotkeys.md`, `docs/spec/zones-drag-and-snap.md`, `GLOSSARY.md`.

## Plan (each step test-first, one commit)

1. Core rule: `PutInZoneTests` (red) → event, handle case, `WorkspaceState+Zone.swift`, `drop()` through `snap`; `DropTests`, `CycleZoneTests` stay green. Random generator draws the press, `zonePuts` counter.
2. Key plumbing: `HotkeyTests` (F-key codes) → `Hotkey.keyCodes`; `KeyCombination.functionKeys`.
3. Settings: `HotkeySettingsTests`, `HotkeyBindingTests`, `HotkeyRowTests`, `SettingsCodecTests`, `SettingsWindowModelTests` → `zoneModifiers`, bindings, `problem`, codec, row, model.
4. Engine: `EngineHotkeyTests` (32 registrations, F2 restore through `FakeWindowSystem`, F3 HUD) — `makeEngine` gains a window-system parameter.
5. Docs and glossary.

## Prior art

- `CycleZoneTests.desk(...)` (front window via `.activated`, arrangement A test) for `PutInZoneTests`.
- `DropTests.dragAndDrop` for the hotkey-equals-drop comparison (copied as a private helper).
- `BuildModeTests` for `chooseTemplate` (Priority) and `setBuildMode`; `ZoneDividerTests`/`DropTests` for a divider move.
- `EngineEffectsTests.launchedEngine` for an Engine with a Terminal window.

## Defaults and risks

- Defaults: every "Default taken" in the Issue's Notes, as written.
- `HotkeySettingsTests."a family's modifiers apply to all nine digits…"` lists every binding name, so it gains the zone family too (the Issue names only the default-table test); this pins the new behaviour, no assertion is weakened.
- Random seeds: the new draw sits in the free band of the `hotkeys` generator; if a guard counter drops to 0 the band is tuned, never the counter.
- Manual check after install (owner's Mac, real apps) is outside this build step.

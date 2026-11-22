# 02 discovery: move the shown workspace to the other display

The Issue's Notes name every file; the names hold on main at c6f6e86 (line numbers moved with 06, 01, 05, 04, 03).

## Files that change

- New `Sources/KokoCore/Displays/DisplayDirection.swift`; `Events/Event.swift` (`moveShownWorkspace` after `cycleVariant`); `Workspace/WorkspaceState+Handle.swift:91-93` (dispatch).
- New `Workspace/WorkspaceState+MoveWorkspace.swift`: `moveShownWorkspace(_:)`, built on `reassertEveryDisplay()` and `focusEffect(on:)` (`WorkspaceState+Switch.swift:224, 306`), the mode reset as `switchDesk` (`:39-43`).
- Keys: `Hotkeys/KeyCombination.swift:40` ("←", "→" in `bindableKeys`); `KokoPlatform/Hotkeys/Hotkey.swift:34-41, 66-67` (0x7B, 0x7C; doc says F10 or the up arrow).
- Settings: `HotkeySettings.swift:37-90` (two bindings after `cycleVariant`), `+Codable.swift` (two keys), `HotkeyRow.swift` (two rows), `SettingsWindowModel.swift:142` (shortcut case list).
- Tests: new `MoveWorkspaceTests`; `HotkeySettingsTests`, `HotkeyBindingTests`, `HotkeyRowTests`, `SettingsCodecTests`, `SettingsWindowModelTests`, `HotkeyTests`, `EngineHotkeyTests` (33/66 → 35/70), `RandomEvents.swift:233` area, `RandomSequenceTests.swift:229, 439` (+ any third switch).
- Smoke: `scripts/smoke/displays.py` (`move_the_shown_workspace` after `switch_only_the_other_display` in A and B), `scripts/smoke.sh:16`.
- Docs: `docs/spec/displays.md`, `send-and-hotkeys.md`, `switching-and-show-all.md`, `menu-bar-and-login.md`, `docs/decisions/future-candidates.md`, `GLOSSARY.md`.

## Plan (each step test-first, one commit)

1. Core rule: `MoveWorkspaceTests` (fixture A/B, three displays, one display, empty workspace, show all, build + prompt, previous, left-alone comeback) → `DisplayDirection`, event, handle, the rule; random generator draws it, `workspaceMoves` counter.
2. Arrow keys: `HotkeyTests` → `Hotkey.keyCodes`; `HotkeySettingsTests` bindable-keys set → `bindableKeys`.
3. Settings: `HotkeySettingsTests`, `HotkeyBindingTests`, `HotkeyRowTests`, `SettingsCodecTests`, `SettingsWindowModelTests` → bindings, codec, rows, model.
4. Engine: `EngineHotkeyTests` (35/70, arrangement A ⌃⌥⌘→ with a shared `CallLog` for the state write before the restores, bar snapshot).
5. Smoke script; 6. spec and glossary.

## Prior art

- `TwoDisplayDesk` (fixture A, Terminal 11 / Notes 21) for the core tests; `PutInZoneTests` for Halves zones; `FocusedDisplaySwitchTests` and `LeftAloneComebackTests` for the left-alone comeback; `ShowAllTests` for show all.
- `EngineHotkeyTests` arrangement A F1 test; `EngineBarSnapshotTests` / `EngineRuntimeStateTests` for `CallLog` ordering.

## Risks and defaults

- Defaults: every "Default taken" in the Issue's Notes, as written.
- No restore code of its own: `assertDesk` already restores members shown with another display as their own. The test pins one `.restore` per window and no `.park`.
- Random seeds: the press sits in a free band of `hotkeyPress`; if a guard counter drops to 0 the band or length is tuned, never the counter or seed.
- The manual check on the owner's Mac (install, real apps, `scripts/smoke.sh displays`) is outside this build step.

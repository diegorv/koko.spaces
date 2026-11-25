# Issue 03 discovery

## Files that change
- `Sources/KokoCore/Hotkeys/HotkeySettings.swift:40-83`, `HotkeySettings+Codable.swift:6-49`: `reorderWorkspaceRight`/`reorderWorkspaceLeft`, default ⌃⌥⌘→/⌃⌥⌘←, last in the bindings table.
- `Sources/KokoCore/Hotkeys/HotkeyRow.swift:4-66`, `SettingsWindow/SettingsWindowModel.swift:212`: two rows.
- New `Sources/KokoCore/Workspace/ReorderDirection.swift` (`right`, `left`); `Events/Event.swift:92` `case reorderWorkspace(ReorderDirection)`; `WorkspaceState+Handle.swift:121`.
- New `Sources/KokoCore/Workspace/WorkspaceState+Reorder.swift`: the rule.
- `Sources/KokoPlatform/Engine/Engine.swift:404` (`process`): after a `reorderWorkspace`, `takeRuleSettings` with the core's renumbered `appRules`/`preferredDisplays`. Variants already follow: `writeVariantsIfChanged` rebuilds `settings.variants` from the state by number.
- `Sources/KokoPlatform/Engine/EventLogLine.swift:112,153`.
- Tests: new `ReorderWorkspaceTests` (core), `HotkeySettingsTests`, `HotkeyBindingTests`, `HotkeyRowTests`, `SettingsWindowModelTests`, `SettingsCodecTests`, `EngineHotkeyTests` (registered set, counts 35/70), `EngineRequestTests` (settings after a take and an exchange), `EventLogLineTests`, `RandomEvents`, `RandomSequenceTests`, `RandomEngineRun`, `EngineRandomSequenceTests`.
- Docs: GLOSSARY (Reorder, Hotkey bindings), `docs/spec/send-and-hotkeys.md`, `docs/spec/workspaces.md` ("The number never changes", out-of-scope list :175), `docs/spec/displays.md:61`, `docs/decisions/future-candidates.md:101`. `KokoCommand.help` has no hotkey list: unchanged.

## Plan
1. Core rule test-first (`ReorderWorkspaceTests`): exchange, gap, 9/→, 1/←, no number, default names on both sides, kept names, sort with unnumbered last, desk/members/placements untouched, only `.announce`, rules and preferred displays renumbered in the core copy, two displays (only the focused display's workspace is chosen).
2. Hotkeys + rows + codec and their tests.
3. Engine: settings write after the event; EngineRequestTests read the saved settings after a take and an exchange (rules, preferred displays, variants).
4. EventLogLine; random sequences (own `SplitMix64` per generator, guard counters).
5. Docs.

## Prior art
- Issue 01 (`work/01`) for the hotkey plumbing (`moveShownWorkspace`: defaults, rows, codec, log line, random generator and guard).
- `EngineRequestTests` `rulingEngine` + `SavedSettings` for reading `settings.json` writes.
- `RandomEvents.displayFocus`/`goneDisplayEvent` (own generator) and `RandomEngineRun.focusDisplay` (`focusDisplayDraws`).

## Defaults taken
- HUD names the workspaces by their names before the reorder ("Workspace 2 is now 3 · Workspace 3 is now 2", as the hand check), joined by " · ".
- Rules and preferred displays: the two numbers are exchanged in both maps even in the gap case, so a rule or preference left on the free number (its workspace deleted) moves to the old one rather than being lost or merged.
- View, build mode, name prompt and show all are left as they are: nothing moves, no `focus`.
- Row titles "Reorder workspace right" / "Reorder workspace left".

## Risks
- The Engine writes the core's copy of the rules; it equals the settings' because `appRulesChanged` follows every settings change.
- A new random event shifts later events of a seed; drawn rarely, from its own generator, after `goneDisplayEvent`.

# Issue 04 discovery: monitor preferences per profile, by slot

Builds on `work/01` (slots, profiles, `usage`, `profileReply`) and `work/03` (`savedArrangement`, the display-change restore). Only the differences are listed.

## Files that change

- `Sources/KokoCore/Displays/DisplayProfile.swift:4`: `preferredDisplays: [Int: String]` (number to slot), decodeIfPresent; `renumbered(_:from:to:)` for every profile.
- `Sources/KokoCore/Settings/UserSettings.swift:31`, `UserSettings+Codable.swift:38`: the top-level `preferredDisplays` is gone; decode migrates its old keys into each profile; `Sources/KokoPlatform/Settings/SettingsField.swift:19` loses `.preferredDisplays`.
- `Sources/KokoCore/Workspace/WorkspaceState.swift:81`: `preferredDisplays` becomes computed (the connected display whose slot is the active profile's preference); `preferredSlots` the active profile's map. `Relaunch.swift:59`, `Reorder.swift:48`, `Handle.swift:132` follow.
- `Sources/KokoCore/Workspace/WorkspaceState+DisplayAssignment.swift:51`: the arrival pick reads the preference when the combination has no saved arrangement.
- `Sources/KokoCore/Events/Event.swift:88`, `Sources/KokoPlatform/Engine/EventLogLine.swift:134`: `appRulesChanged(rules:)`; preferences travel in `displayProfilesChanged`.
- `Sources/KokoCore/Settings/AppRule.swift:66`: `renumbered` for rules only, the dictionary step shared with profiles.
- CLI: `CommandRequest.swift:72` (`prefer(workspace:slot:)`, wire key `slot`), `CommandParser.swift:550`, `CommandResolver.swift:886` (`resolvePrefer` against profiles, `resolveDelete` message), `CommandReply.swift:227` (`{slot, workspace}`), `CommandLogLine.swift:170`, `KokoCommandHelp.swift:106,526`, `KokoCommand.swift:180`, `Engine+ReadModel.swift:78,140,163`, `Engine+Settings.swift` (`profileReply` takes a resolver; `renumberRuleSettings` renumbers profiles; `setPreferredDisplay` removed), `Engine.swift:463`.
- `Sources/KokoCore/ReadModel/ReadModel.swift:234,409`: `preferredDisplay` is the slot; schema 10 (e2e 9 to 10).
- `Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift:259`, `Sources/KokoSpaces/SettingsWindowView.swift:276`: the Displays page shows each number's slot, read-only.
- Docs: `docs/spec/displays.md`, `docs/spec/cli.md`, `docs/spec/koko-state.md`, `docs/spec/persistence-and-recovery.md`, `docs/adr/0011` (amendment), `GLOSSARY.md`, `skills/koko/SKILL.md`.

## Plan

1. Core tests first, new `Tests/KokoCoreTests/MonitorPreferenceTests.swift` (copy `SavedArrangementTests` displays and profiles): the five core criteria. Then `DisplayProfile.preferredDisplays`, computed `preferredDisplays`, the arrival pick.
2. Move storage: settings codec and migration (test in `UserSettingsTests`), event shape, renumber; port the existing preference tests (app rules, move, reorder, renumber, delete) to a profile preference.
3. Platform test first, `Tests/KokoPlatformTests/EngineProfilesTests.swift`: `koko prefer <ws> <slot>` and `--clear` round-trip through `settings.json`; an unknown slot is `usage`. Then resolver, Engine.
4. Read model, rules listing, Settings page, docs.

## Defaults taken

- The readers that exist (a `switch` rule's hidden workspace, a move's and a replug's filler) keep reading the preference, now through the active profile's slots. "Nothing else reads it" is read as no new reader beyond a new monitor's pick.
- The pick runs where a display gets no returning workspace (`assignWorkspacesToDisplays`' last step): the returning rules of ADR-0010 come first; a returning workspace is never picked. Read only when the active profile has no saved arrangement for the combination.
- Known slots for `koko prefer`: `built-in`, the active profile's rule slots and the connected displays' slots (`externo 01#1`), matched without case and stored as spelled there. No active profile: `refused`; unknown slot: `usage` with the known slots as choices.
- Migration at settings decode: an old key `<uuid>#<i>` becomes the slot of the first rule whose `uuids` hold that UUID, in every such profile, unless the profile has its own entry. Name rules cannot match a key (no name is saved), so those entries drop. The next settings write drops the top-level key. The build cannot read the owner's `settings.json`, so the Comment cannot list the owner's dropped entries.
- `koko state`'s `preferredDisplay` and `koko rules`' entries name the slot; no preference is `null` / no entry. Schema 10, since the value changes meaning.

## Risks

- Many tests built preferences with `appRulesChanged(…, preferredDisplays:)`; porting them to a profile can add the "combinação nova" HUD line to display-change tests with an active profile.

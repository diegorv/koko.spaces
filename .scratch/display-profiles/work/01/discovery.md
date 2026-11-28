# Issue 01 discovery: profiles and slot rules

## Files that change

- `Sources/KokoCore/Displays/Display.swift:2` gains `isBuiltIn` (not saved, like `name`); `Sources/KokoPlatform/Displays/LiveDisplayProvider.swift:16` reads it with `CGDisplayIsBuiltin`.
- New `Sources/KokoCore/Displays/SlotRule.swift`, `DisplayProfile.swift`: the rule, the profile, and the pure classification (`SlotRule.slots(of:rules:)`).
- New `Sources/KokoCore/Displays/ProfileChange.swift`: the six edits as a value with a pure `applied(to:active:)` that refuses unknown names as `usage`.
- `Sources/KokoCore/Settings/UserSettings.swift:31`, `UserSettings+Codable.swift:7`, `Sources/KokoPlatform/Settings/SettingsField.swift:5`: `profiles` and `activeProfile`.
- `Sources/KokoCore/Events/Event.swift:88`, `WorkspaceState.swift:77`, `WorkspaceState+Handle.swift:126`, `Sources/KokoPlatform/Engine/EventLogLine.swift:63,132,180`: `displayProfilesChanged`, stored transient like `appRules`; `WorkspaceState.slots` computed from `displays` and the active profile.
- `Sources/KokoCore/Command/CommandRequest.swift`, `CommandParser.swift:69`, `CommandReply.swift:30,221`, `CommandErrorCode.swift:5`, `CommandTransportResult.swift:17`, `Sources/KokoPlatform/CommandSocket/CommandLogLine.swift:79,98,201`, `Sources/KokoPlatform/Engine/Engine+ReadModel.swift:145`, `Engine+Settings.swift:84`, `Engine+Launch.swift:36`, `Sources/KokoCore/ReadModel/KokoCommand.swift:112`, `KokoCommandHelp.swift:40`: the `profile` and `display-rule` commands.
- `Sources/KokoCore/ReadModel/ReadModel.swift:22,306`: displays get `slot` and `uuid`, schema 8; `RulesListing` gets `displays`.
- `Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift:199`, `Sources/KokoSpaces/SettingsWindowView.swift:93`: the Displays page lists the active profile's rules, read-only.
- Docs: `docs/spec/displays.md`, `docs/spec/cli.md`, `docs/spec/koko-state.md`, `GLOSSARY.md`, `skills/koko/SKILL.md`. e2e: schema 7 to 8 in `e2e/src/oracles/state.ts`, its test data and the fixtures copied from `ReadModelTests`.

## Plan

1. Core tests first (`Tests/KokoCoreTests/DisplaySlotTests.swift`): the four classification criteria, against `WorkspaceState.slots` fed by `displayProfilesChanged`.
2. Settings codec for `profiles`/`activeProfile`, then `ProfileChange` with parser and request round-trip tests.
3. Engine: `profileReply` as `ruleReply` does (settings taken before the event, dry run writes nothing); reads `.profiles` and `.displayRules`. Platform test `Tests/KokoPlatformTests/EngineProfilesTests.swift` drives `CommandParser.parse` into `Engine.reply`.
4. Read model and `koko rules` show each display's slot, then the Settings page, then the docs.

Prior art: `rule-set`/`prefer` (`CommandResolver.resolveRuleSet`, `Engine.ruleReply`, `EngineRequestTests` rule tests, `CommandParserTests`, `CommandRequestTests`).

## Defaults taken

- An unknown profile or slot is a reply with a new error code `usage`, exit 2, the code the client already prints for its own usage errors; `choices` lists the names that exist.
- `slot` in `koko state` is live, `null` from the file (koko saves neither names nor which panel is built in), and stays out of the revision key, as `name` does. The rules change is a display change only in that the core re-classifies at once; no effect is emitted.
- `unclassified` is printed as the `slot` value; slot names `built-in`, `unclassified`, blank or containing `#` are refused as usage errors.
- One rule per slot in a profile; `add-uuid` adds to that rule's list, so a rule may hold a name and UUIDs. Names match case-insensitively; profile and slot names are matched without case.
- "Empty slots for later Issues": later Issues add their keys to a profile; nothing is written for them now.
- A new profile is not made active; `profile use` does that. Removing the active profile leaves none active.

## Risks

- Many exhaustive switches over `CommandRequest`, `Event` and `CommandReply.Outcome`; exact-JSON tests and the e2e fixtures that copy them change with schema 8.

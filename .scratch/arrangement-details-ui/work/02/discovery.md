# Issue 02 discovery: a saved arrangement says when it was saved and what layouts it holds

## Files that change

- `Sources/KokoCore/Displays/SavedArrangement.swift`: `savedAt: Date?`, coded by hand as an ISO 8601 UTC string, an optional key.
- `Sources/KokoCore/Events/Event.swift:97`: `case saveArrangement(at: Date)`.
- `Sources/KokoCore/Workspace/WorkspaceState+SavedArrangements.swift:18`: the rule stamps `at`, truncated to the second
  (that is what the file and the CLI keep, so a round trip compares equal); `+Handle.swift:154` passes it.
- `Sources/KokoCore/Command/CommandResolver.swift:941`: `resolveArrangement(_:in:at:)`; `savedCombination` lifted out
  so `show` refuses exactly as `apply` and `remove` do; new `resolveArrangementShow(combination:in:appName:)`.
- `Sources/KokoCore/Command/CommandReply.swift:334`: `SavedArrangementEntry.savedAt` (always written, `null` for none);
  new outcome `.arrangement(SavedArrangementDetail)` under the wire key `arrangement` (new file
  `Sources/KokoCore/Command/SavedArrangementDetail.swift`, Codable, every key always written).
- `Sources/KokoCore/Command/CommandRequest.swift:98/164`: `.arrangementShow(combination:)`, wire `arrangement-show`.
- `Sources/KokoCore/Command/CommandParser.swift:611`: `arrangement show [<combination>]`; any option or a second operand
  is a usage error decided here.
- `Sources/KokoCore/ReadModel/KokoCommand.swift:116`: prints the detail pretty with sorted keys.
- `Sources/KokoCore/ReadModel/KokoCommandHelp.swift:620`: lists `show`.
- `Sources/KokoPlatform/Engine/Engine.swift:191`: injected `wallClock: @MainActor () -> Date = Date.init`;
  `Engine+Settings.swift:156` passes it; `Engine+ReadModel.swift:151` answers `.arrangementShow` with a `read`;
  `CommandLogLine.swift` and `Engine+Menu.swift` switches gain the new cases.
- `Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift:240`: `SavedArrangementItem.savedLine: String?`,
  `Saved <medium date, short time>` (`DateFormatter.localizedString`, local zone); `SettingsWindowView.swift:637` draws it.
- Docs: `docs/spec/cli.md`, `displays.md`, `persistence-and-recovery.md`, `menu-bar-and-login.md`, `docs/manual-checks.md`
  check 16, the spec's Out of scope already amended.

## Plan (test first at each seam)

1. `SavedArrangementTests`: a save at a fixed time stores it; a later save replaces it. Event + rule.
2. `RuntimeStateCodecTests`: round trip with `savedAt`, a file without it decodes nil, schema version unchanged.
3. `CommandReplyTests`/`KokoCommandTests`: `arrangement list` prints `savedAt`, `null` without one.
4. `CommandResolverTests` (show detail), `CommandParserTests`, `CommandRequestTests`: the `show` scenario of the Issue.
5. `EngineArrangementTests`: the menu's Save over a saved one writes the fake wall clock's time into `state.json`.
6. `SettingsWindowModelTests`: `Saved …` line with a time, none without. Then help and docs.

## Prior art

Issue 01's work folder (`work/01`) for the Settings rows; `resolveArrangement` refusals; `ArrangementsListing` for a
typed read reply; `ReadModel.VariantZone` for the zone keys.

## Risks and defaults taken

- Every `.handle(.saveArrangement)` in tests becomes `.saveArrangement(at:)` (patterns without bindings still match).
- A saved workspace deleted since: `number` `null`, `name` the saved name. A member gone since (or of a deleted
  workspace): `app`, `bundleId`, `title` and `key` all `null`. A member with no tracked window: `key`/`title` `null`.
- `windows` ordered by member id, as `koko state` orders them; `slot` `null` if the saved displays do not name it.
- `variant` is the saved variant's number from 1, as `koko variant` and `koko state` number them.
- The Settings line joins the row's one subtitle (`LabeledContent` label), after the slot lines.

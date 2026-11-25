# Issue 04 discovery: koko switch switches a display, with --dry-run and --if-rev

## Files that change
- `Sources/KokoCore/Events/Event.swift:21-23`: `switchTo(WorkspaceID, display: DisplayID? = nil)`, doc from `switchToNumber` (:24-27).
- `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:75-76`: `.switchTo` maps a display that is not connected to nil, as `.switchToNumber` (:77-80).
- `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:88`: `.switchTo(row.id, display: nil)`.
- `Sources/KokoPlatform/Engine/EventLogLine.swift:79`: binds the display, prints it like `switchToNumber`.
- `Sources/KokoCore/Command/CommandErrorCode.swift`: every reply code of the table; `exitStatus` stays one switch with no default (3, 4, 5, 69).
- `Sources/KokoCore/Command/CommandRequest.swift`: `` `switch`(workspace:display:isDryRun:ifRevision:) `` and its wire keys.
- `Sources/KokoCore/Command/CommandReply.swift`: `Outcome.mutation(Mutation)` (`changed`, `revision`, `dryRun`, `focusOnly`, `display`, `messages`, `workspace`, nulls written); `failure(Failure, revision: String? = nil)` (an Engine refusal carries the revision, spec Reply); an error code the client does not know decodes as `protocol_mismatch`.
- `Sources/KokoCore/Command/CommandParser.swift:21-33`: `socket(CommandRequest, json: Bool)`; `switch` with its flags in any order; `switch --help`.
- New `Sources/KokoCore/Command/CommandResolver.swift`: `CommandResolution`, `CommandResolver.resolveSwitch(workspace:display:in:)`, with `display(_:in:)` and `workspace(_:in:)` shared for later commands.
- `Sources/KokoCore/Command/CommandTransportResult.swift:16-19`: `.mutation` exits 0.
- `Sources/KokoCore/ReadModel/KokoCommand.swift:57-117`: `--json` output, client-decided error JSON, help text.
- `Sources/KokoPlatform/Engine/EngineRequest.swift:63`: `refused(code: CommandErrorCode, …)`.
- `Sources/KokoPlatform/Engine/Engine+ReadModel.swift:20`: `reply(to:app:)` routes `switch` to a new `Engine+Mutation.swift` (builds the `EngineMutation<CommandResolution>`, maps `EngineReply` to `CommandReply`). `LiveCommandSocketServer` needs no change: it forwards every decoded request to the handler.
- Tests: new `CommandParserTests`, `CommandResolverTests`; `SwitchTests`, `KokoCommandTests`, `CommandReplyTests`, `CommandRequestTests`, `EngineRequestTests` (:397 refusal code), `LiveCommandSocketTests`, `RandomEvents.swift:153-154`, `RandomEngineRun.swift` (new `cliRequest` input), `EngineRandomSequenceTests` guard list.
- Docs: `docs/spec/cli.md`, `docs/spec/switching-and-show-all.md:30`, `GLOSSARY.md` Dry run after Revision.

## Plan
1. `Event.switchTo` display (SwitchTests first) -> verify SwitchTests, StatusMenuModelTests, FocusedDisplaySwitchTests, SwitchURLTests, EventLogLineTests.
2. Error codes, request, reply, parser (CommandParserTests, KokoCommandTests exit table first).
3. Resolver (CommandResolverTests first).
4. Engine `switch` (EngineRequestTests first), socket end-to-end, random runs.
5. KokoCommand output (`--json`, client error JSON), docs, targeted checks.

## Prior art
- Work folder 02: `launchedEngine()`, held writes, `CallLog` order. Work folder 03: `reply(to:app:)` and `LiveCommandSocketTests."state over the socket returns the engine's read model"` (Engine on fakes + real server). `OtherDisplayWorkspaceTests.desk()` for fixture A with two shown workspaces.

## Risks
- `RandomEvents` consumes its `escapes` generator for the switch display, so seeded sequences shift; guard counts are re-run.
- The new `RandomEngineRun` input awaits `perform` inline; while untrusted it is refused at once.

## Defaults taken
- `--json` among the arguments makes any client-decided error print the JSON object, so `ping --json` and `state --json` (usage errors) now print it too (spec Reply: "With `--json` among the arguments"); two rows of the offline table change.
- `switch --help` prints the general help, as `state --help` does.
- A key "from `lidClosed` that fixture A lacks" does not exist (lidClosed holds the AW, which A has); the test uses `Fixtures.mainDisplay.id`.
- No resolver context yet: switch needs no templates or rules (Issue 08 adds it).
- `1`...`9` is exactly one digit; `id:` followed by an integer is an id; anything else is a name, compared with `lowercased()`.
- A flag value starting with `-` counts as a missing value (no selector or revision starts with one); a repeated flag keeps the last value.

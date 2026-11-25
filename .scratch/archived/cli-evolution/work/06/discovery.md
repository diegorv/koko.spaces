# Issue 06 discovery: koko rename, koko delete and koko show-all

Repeats the `switch`/`send` pattern of work folders 04 and 05 (request case, parser, resolver, `Engine.reply(to:app:)` routing, help, docs). Only the differences are listed. No Event, no Engine change beyond routing.

## Files that change
- `Sources/KokoCore/Command/CommandRequest.swift:9-17,54,60`: `rename(workspace:name:isDryRun:ifRevision:)`, `delete(workspace:display:isDryRun:ifRevision:)`, `showAll(isDryRun:ifRevision:)`; wire command `show-all`, new key `name`. `--yes` does not travel: the client enforces it.
- `Sources/KokoCore/Command/CommandParser.swift:24-29,115-149`: `parseRename`, `parseDelete`, `parseShowAll`; `MutationFlags.read` gains `acceptsYes` (`--yes` elsewhere stays "unknown option").
- `Sources/KokoCore/Command/CommandResolver.swift:38-111`: `resolveRename`, `resolveDelete`, `resolveShowAll`.
- `Sources/KokoCore/DeleteConfirmation/DeleteConfirmationModel.swift:19-36`: `init?(_:deleting:on:)` holds the body; `init?(_:deleting:)` delegates with `targetDisplay`.
- `Sources/KokoPlatform/Engine/Engine+ReadModel.swift:22-34`: three routing branches into `commandReply`.
- `Sources/KokoCore/ReadModel/KokoCommand.swift:15-66`: usage lines, one paragraph each, the `--yes` rule, leaving show all with `koko switch`.
- Tests: `CommandParserTests`, `CommandRequestTests` (wire lines), `CommandResolverTests`, `KokoCommandTests` (`offlineCommands` gains `delete 3`, `rename 2 " "`), `EngineRequestTests`.
- Docs: `docs/spec/cli.md` (three sections, intro, exit table, Not covered), `docs/spec/workspaces.md:115,146`.

## Plan
1. `DeleteConfirmationModel.init?(_:deleting:on:)` (refactor) -> DeleteConfirmationModelTests unchanged.
2. Requests + parser, test first (CommandParserTests, CommandRequestTests, KokoCommandTests).
3. Resolver, test first (CommandResolverTests).
4. Engine routing, test first (EngineRequestTests), help text.
5. Docs; targeted checks (typecheck, the touched test files, DeleteTests, DeleteConfirmationModelTests, ShowAllTests, StatusMenuModelTests).

## Prior art
- Resolver desks: `CommandResolverTests.desk()` and `TwoDisplayDesk.focus(_:in:)` (click on the AW2724HF), then `.newWorkspace` on the AW (build display AW, `previous` Workspace 2, prompt open) for the name-prompt refusal; plus `.rename`, `.setBuildMode(false)` for the three-workspace desk.
- Engine: `arrangementAWithAHiddenWorkspace()` and the held-write pattern of "a switch is answered after state.json is written"; show all on the one-laptop launched engine after `.newWorkspace` parks Terminal's windows 11 and 12.

## Risks
- A name that starts with `-` reads as a flag (no `--` terminator), as for every other operand.
- The name-prompt refusal reuses the "koko keeps at least one workspace per display" reason: the Issue asks for one nil check and "that reason", so the message is the same for both nil cases.

## Defaults taken
- Usage texts: "rename needs a workspace", "rename needs a name" (missing or blank), "rename takes a workspace and a name: …"; "delete needs a workspace", "delete takes one workspace: …", "delete needs --yes"; "show-all takes no arguments: …". `--display` on rename/show-all is "unknown option for <cmd>: --display".
- Delete resolves the display first, then the workspace (as `switch`), then the destination.
- The resolver also refuses a blank name that reaches it over the socket (`refused`, "rename needs a name"), as the spec lists a blank name among the resolver's up-front checks.

# Issue 04 discovery

Repeats Issue 03's rule (`work/03`) behind a CLI command; lists only what differs.

## Files that change
- `Sources/KokoCore/Events/Event.swift:96`: new `case renumberWorkspace(WorkspaceID, to: Int)`; `WorkspaceState+Handle.swift:123` routes it.
- `Sources/KokoCore/Workspace/WorkspaceState+Reorder.swift`: the rule moves into `renumberWorkspace(_:to:)`; `reorderWorkspace` keeps its refusals and calls it. A shared `AppRule.renumbered(...)` exchanges two numbers in the rules and preferred displays, for the core's copy and the Engine's.
- `Sources/KokoPlatform/Engine/Engine+Settings.swift:113-131` (`renumberRuleSettings`) uses the shared exchange and a number change on either side may be nil; `Engine.swift:408` runs it after `.renumberWorkspace` too.
- `Sources/KokoPlatform/Engine/EventLogLine.swift:113,154`: `renumberWorkspace to <n>`.
- CLI: `CommandRequest.swift` (`.renumber(workspace:number:isDryRun:ifRevision:)`, `Command.renumber`, key `number`), `CommandParser.swift` (`parseRenumber`), `CommandResolver.swift` (`resolveRenumber`), `Engine+ReadModel.swift:69` (the case), `KokoCommand.swift` (usage line, paragraph, `acted` list).
- Docs: `docs/spec/cli.md` (intro list, index row, section), `docs/spec/workspaces.md:189` (out-of-scope line), `skills/koko/SKILL.md`.
- e2e: `e2e/src/drivers/koko.ts:100` (`contractCommands`), a `renumber` method; `koko.test.ts`.
- Tests: `ReorderWorkspaceTests` (renumber cases), `CommandParserTests`, `CommandRequestTests`, `CommandResolverTests`, `EngineRequestTests`, `EventLogLineTests`, `KokoCommandTests`; exhaustive `Event` switches in `RandomSequenceTests`.

## Plan
1. Core test-first: `renumberWorkspace` to a held number (exchange), a free one, the same number, out of range; an unnumbered workspace to a free and to a held number; Issue 03's tests stay green on the shared rule.
2. Engine: settings follow for `renumberWorkspace` (EngineRequestTests reading `settings.json`).
3. CLI end to end: parser, request encoding, resolver, Engine reply (real, dry run writing no settings, same number `changed: false`, unknown workspace).
4. Help, docs, skill, e2e driver and its test.

## Prior art
- `work/03`: the reorder rule and its Engine settings tests (`rulingEngine`, `SavedSettings`).
- `parseRename`/`resolveRename` (two operands, no display) and the `swap` tests in `CommandParserTests`, `CommandRequestTests`, `CommandResolverTests`, `EngineRequestTests`.

## Defaults taken
- One rule for what is kept by number: entries on the old number go to the new one and entries on the new number go to the old one; with no old number they are dropped. So an unnumbered workspace taking a held n drops n's rules and preferred display (their workspace now has no number), and one taking a free n drops a deleted workspace's leftovers on n. Variants follow by themselves (`writeVariantsIfChanged`).
- Default names follow only between two numbers; a workspace with no number before or after keeps its name.
- HUD/messages: "<name> is now <n>", plus " · <other> is now <old>" or " · <other> now has no number".
- `acted.workspace` is the workspace as the resolver read it (before the renumber), as for `rename`.
- A raw socket request with n outside 1-9 is `refused`; the client makes it a usage error first.
- Usage texts: "renumber needs a workspace", "renumber needs a number", "renumber needs a number from 1 to 9: <n>", "renumber takes a workspace and a number: …".
- Random sequences do not draw the new event (not in the criteria); their exhaustive switches list it.

## Risks
- Refactoring Issue 03's rule onto the shared body: its tests guard the announces and settings.

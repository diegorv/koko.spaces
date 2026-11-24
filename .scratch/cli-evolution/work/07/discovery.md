# Issue 07 discovery: koko new creates a named workspace without the prompt

Repeats the request/parser/resolver/routing/help/docs pattern of work folders 04-06. Differences: a new core Event, the reply's `workspace` (first command to set it, through `refine`), and the random-sequence branches.

## Files that change
- Core: `Sources/KokoCore/Events/Event.swift:40` (`createWorkspace(name:display:)` after `newWorkspace`), `WorkspaceState+Handle.swift:87-88` (resolve the display as `.delete` does, via `connected(_:)`), `WorkspaceState+Switch.swift:74` (`createWorkspace(named:on:)` after `newWorkspace`: guard `desk.shown[display] != nil`, `mintWorkspace()`, `rename` when a name is given, `switchTo`).
- `Sources/KokoPlatform/Engine/EventLogLine.swift:73-121`: `kind` and `isSwitch` are exhaustive; `createWorkspace` logs as "createWorkspace" (never the name), not a switch (its `shown` change is logged anyway).
- CLI: `CommandRequest.swift` (`new(name:display:isDryRun:ifRevision:)`, wire command `new`), `CommandParser.swift:25-33` (`parseNew`), `CommandResolver.swift` (`resolveNew`, `CommandReply.Workspace.added(before:after:)`), `Engine+Command.swift:8` (`commandReply` gains an optional `refine` forwarded into `EngineResolution`), `Engine+ReadModel.swift:22` (`.new` branch passing the refine), `KokoCommand.swift:15` (help).
- Tests: `NewWorkspaceTests`, `CommandParserTests`, `CommandRequestTests` (wire line), `CommandResolverTests`, `EngineRequestTests`, `RandomEvents`, `RandomSequenceTests`, `RandomEngineRun`, `EngineRandomSequenceTests`, `KokoCommandTests` if a `new --help` row is cheap.
- Docs: `docs/spec/cli.md` (section, intro, exit table, reply `workspace`, help list, Not covered), `docs/spec/workspaces.md:3,27`.

## Plan
1. Event + rule, test first (the six `NewWorkspaceTests` cases) -> `scripts/test-file.sh` on NewWorkspaceTests, SwitchTests, OtherDisplayWorkspaceTests, NamePromptModelTests.
2. RandomEvents slice `0.1..<0.105` of `hotkeyPress` (name "Mail", nil or "   ", `switchDisplay`), RandomSequenceTests counter + `switchLeftTheOtherDisplaysAlone` -> RandomSequenceTests for the three seeds.
3. Request + parser, test first -> CommandParserTests, CommandRequestTests, KokoCommandTests.
4. Resolver + lookup, test first -> CommandResolverTests.
5. Engine routing with refine, test first -> EngineRequestTests; RandomEngineRun `new` request -> EngineRandomSequenceTests.
6. Help, docs; targeted checks.

## Prior art
- Core tests: `NewWorkspaceTests.launched(alsoNumbered:)` and the fixture A ⌃⌥⌘N test (`:309-338`).
- Engine: "a switch is answered after state.json is written" (held write), "a dry-run switch moves no window and keeps the revision".

## Design choice
- The refine is not on `CommandResolver.Resolved` (that is `Equatable`, which a closure breaks). `commandReply(app:ifRevision:isDryRun:refine:resolver:)` takes it and puts it on the `EngineResolution`, so Issue 02's one refine closure carries it; `EngineRequest.swift` is unchanged.
- `RandomEngineRun.Input.cliRequest` gains the command (`cliRequest(CLICommand)`, `switch` or `new`), so the guard test can expect a `new`; no new `Kind`.

## Risks
- The `hotkeyPress` slice and the extra draw in `sendCommand` shift every seed's sequence; every counter must stay > 0 (move the slice, never weaken).
- A `--name` value that starts with `-` reads as a missing value (`MutationFlags`), so such a name cannot be given; same rule as every other value flag.

## Defaults taken
- Usage texts: "new takes no arguments: <operands>", "new needs a name that is not blank" (blank `--name`), "--name needs a value" (from `MutationFlags`).
- The resolver passes a blank name from a raw socket request through; the core names it "Workspace n" (the Issue keeps that core rule).
- The core's `createWorkspace` with a blank name still mints and switches (blank = nil).

# Issue 15 discovery: koko move-workspace

Repeats work folder 14's pattern (one core event, request/parser/resolver, Engine routing, random draws, help, docs). Differences: a required `--display`, an event extracted from the ⌃⌥⌘→ rule body, three resolver outcomes by where the workspace is shown.

## Files that change
- `Sources/KokoCore/Workspace/WorkspaceState+MoveWorkspace.swift:21-37`: extract `swapShownWorkspaces(from:to:)`; `moveShownWorkspace` keeps `:22-28` and calls it.
- `Sources/KokoCore/Events/Event.swift:87`: `swapShownWorkspaces(from:to:)` after `moveShownWorkspace`.
- `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:117`: one case.
- `Sources/KokoPlatform/Engine/EventLogLine.swift:105,131`: log line and `isSwitch` (exhaustive).
- `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:44`: the "other display shows it" test becomes a helper `display(otherThan:showing:)`, called by `switchDesk`, `resolveSwitch` (`CommandResolver.swift:71`) and the new resolver (Issue: no second copy).
- `Sources/KokoCore/Command/CommandRequest.swift`: `moveWorkspace(workspace:display:isDryRun:ifRevision:)`, wire `move-workspace`, keys `workspace`, `display`.
- `Sources/KokoCore/Command/CommandParser.swift:25-46`: `parseMoveWorkspace` on `MutationFlags` with `--display`, `--if-rev`.
- `Sources/KokoCore/Command/CommandResolver.swift:~75`: `resolveMoveWorkspace` (display, workspace, then none / `switchTo` / `swapShownWorkspaces`).
- `Sources/KokoPlatform/Engine/Engine+ReadModel.swift:~28`: route through `commandReply`.
- `Sources/KokoCore/ReadModel/KokoCommand.swift`: usage line + help paragraph.
- Tests: MoveWorkspaceTests, CommandParserTests, CommandRequestTests (exact JSON), CommandResolverTests, KokoCommandTests (help row), EngineRequestTests, RandomEvents, RandomSequenceTests, RandomEngineRun, EngineRandomSequenceTests (row).
- Docs: `docs/spec/cli.md`, `docs/spec/displays.md:61,283`, `docs/spec/README.md` (if it counts cli rows), `skills/koko/SKILL.md`, spec.md Release gate item 8 only.

## Plan
1. Core test first (MoveWorkspaceTests three tests) -> extraction, event, handle, log line.
2. RandomEvents `displaySwap(state)` (~0.01, escapes) + `displaySwaps` counter -> RandomSequenceTests.
3. Request/parser test first -> CommandRequestTests, CommandParserTests, KokoCommandTests.
4. Resolver test first -> CommandResolverTests (helper extraction kept behaviour-neutral).
5. Engine test first -> EngineRequestTests; RandomEngineRun `move-workspace` CLI draw -> EngineRandomSequenceTests.
6. Help, docs, skill, release gate; targeted checks.

## Prior art
- MoveWorkspaceTests `desk()`, `threeDisplays()`, `deskWithHidden()`, `mapped(_:from:to:)`.
- CommandResolverTests fixture-A switch cases; EngineHotkeyTests ⌃⌥⌘→ on arrangement A (`:228-283`) for the Engine setup; EngineRequestTests held-write cases.

## Risks
- The new random draws shift every seed: guard counters must stay > 0 (tune only the new draw).
- The extraction must keep ⌃⌥⌘→'s state and effects byte-identical (MoveWorkspaceTests, OtherAppMovesTests guards).

## Defaults taken
- Open points 1-4: the Issue's defaults (focus as the hotkey; labelled event; case 1 no events; ADR untouched).
- Usage texts: "move-workspace needs a workspace", "move-workspace takes one workspace: <a b>", "move-workspace needs --display" (checked after the operand count); other flags give "unknown option for move-workspace: <flag>".

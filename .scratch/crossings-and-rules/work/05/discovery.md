# Issue 05 discovery: koko delete names where the windows go

## Files that change

- `Sources/KokoCore/Events/Event.swift:163`: `case delete(WorkspaceID, display: DisplayID?, into: WorkspaceID? = nil)`. The menu alert (`Sources/KokoSpaces/DeleteConfirmation.swift:21`) sends `into: model.destination`, the workspace it named. Nil keeps `deleteDestination` (the core tests and the random events that send it bare).
- `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:160` and `WorkspaceState+Delete.swift:49-88`: `delete(_:into:on:)`. Refusals stay `deleteDestination`'s (it still gives what a shown workspace's display switches to, `:64-79` unchanged); `into` equal to the deleted workspace or unknown changes nothing. Members join `into` (same placement code). Effects: the shown case is unchanged (`switchTo` re-asserts every display: windows of a hidden `into` are parked, of an `into` another display shows restored there); the hidden case re-asserts every display; during show all `bringOnto` the display that shows `into`, if any.
- `Sources/KokoCore/Command/CommandRequest.swift:40, :200, :353, CodingKeys`: `delete(workspace:into:display:isDryRun:ifRevision:)`, `into` a required selector, JSON key `into`.
- `Sources/KokoCore/Command/CommandParser.swift:297-319` (`parseDelete`): value flag `--into`; "delete needs --into <workspace>" (after `--yes`, before `--display`); same selector as the workspace (case-insensitive) "delete --into names the workspace being deleted: <x>". Both exit 2, dry run too.
- `Sources/KokoCore/Command/CommandResolver.swift:423-469` (`resolveDelete`): `into:` resolved by `workspace(_:in:)` after the workspace (no_such_workspace / ambiguous); same id is `refused` "--into names the workspace being deleted". Event `.delete(id, display:, into:)`. First message "N windows moved to <name>" ("1 window"), N the deleted workspace's members with a tracked window; then the removals as today.
- `Sources/KokoPlatform/Engine/Engine+ReadModel.swift:77`: pass `into`.
- `Sources/KokoCore/DeleteConfirmation/DeleteConfirmationModel.swift:25`: the comment about `koko delete` using its `detail` goes; the resolver checks `deleteDestination` for the refusal itself.
- Help `Sources/KokoCore/ReadModel/KokoCommand.swift:27, :131-144`; `docs/spec/cli.md:25, :336-358`; `docs/spec/workspaces.md:129-145`; `skills/koko/SKILL.md:44`; `e2e/src/drivers/koko.ts:353` and `koko.test.ts:91`.

## --display (criterion 3): kept

`--into` decides the windows. `--display` still decides one thing: when the deleted workspace is shown, its display switches (today's rule) and takes the keyboard only when it is the `--display` display; otherwise the focus stays. Help says so. It no longer decides where a hidden workspace's windows go.

## Plan (test-first)

1. Core: `DeleteTests` red tests on fixture A: hidden workspace into a hidden one (windows stay parked, members join), into the workspace the other display shows (restored there), shown workspace into a hidden one that is not the switch target (display switches by today's rule, windows parked), `into` itself or unknown changes nothing. Green in `delete`.
2. Parser and request: `CommandParserTests` (missing `--into` with and without `--dry-run`, same selector), `CommandRequestTests` round trip. Green.
3. Resolver: `CommandResolverTests` (event carries `into`, message wording, refusal for same id, unknown `--into`). Green; update existing delete call sites.
4. Engine: `EngineRequestTests` delete tests with `--into`, dry run included, message "2 windows moved to …".
5. Help, docs, SKILL.md, e2e driver.

## Prior art

`DeleteTests."the windows of a deleted workspace go to the workspace its delete would switch to"`, `OtherDisplayWorkspaceTests` deletes, `CommandResolverTests."a delete names the workspace the windows move to"`, `EngineRequestTests."koko delete moves the windows to the destination and answers after the write"`.

## Risks and defaults

- The CLI reply no longer carries the alert's sentence; the menu alert is unchanged.
- `into` the name prompt's Cancel workspace is allowed: it stays hidden, so Cancel still returns to it.
- Same workspace given twice: usage error when the selectors match as text, `refused` when different selectors resolve to one workspace (the parser cannot resolve).
- Multi-display: Core and Engine tests on fixture A only; not hand-checked on two monitors.

# Issue 14 discovery: koko focus

Repeats work folder 09's pattern (window key, `no_such_window`, left-alone refusal, Engine routing, random draws). Differences: one non-mutating core rule, a positional key, a reply with `focusOnly: true` and `changed: false`.

## Files that change
- `Sources/KokoCore/Events/Event.swift:~44`: `focusWindow(WindowKey)` after `putWindowInZone`.
- `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:~90`: one case.
- `Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:25-26,~58`: `func focusWindow(_:) -> [Effect]` (non-mutating) and `func isShown(_:) -> Bool`; doc sentence extended.
- `Sources/KokoPlatform/Engine/EventLogLine.swift:~92,~127`: log line (exhaustive switches).
- `Sources/KokoCore/Command/CommandRequest.swift`: `focus(window: Int, isDryRun:, ifRevision:)`, wire command `focus`, key `window` (Issue 09's).
- `Sources/KokoCore/Command/CommandParser.swift:25-45`: `parseFocus` on `MutationFlags` + `wholeNumber`; `--display`/`--window` fall to "unknown option for focus".
- `Sources/KokoCore/Command/CommandResolver.swift:~172`: `resolveFocus(window:in:)` on `window(_:in:)` then `isShown`; `CommandResolution.isFocusOnly` doc widened.
- `Sources/KokoPlatform/Engine/Engine+ReadModel.swift:~44`: route through `commandReply`.
- `Sources/KokoCore/ReadModel/KokoCommand.swift`: usage line + help paragraph.
- Tests: new `FocusWindowTests`, CommandParserTests, CommandRequestTests (exact JSON), CommandResolverTests, KokoCommandTests (help row), EngineRequestTests, RandomEvents, RandomSequenceTests, RandomEngineRun, EngineRandomSequenceTests (row).
- Docs: `docs/spec/cli.md`, `docs/spec/switching-and-show-all.md:~161`, `docs/spec/README.md` (cli row counts), `skills/koko/SKILL.md`, spec.md Release gate item 8 only.

## Plan
1. Core test first (FocusWindowTests) -> event, rule, `isShown`, handle, log line.
2. RandomEvents branch in `hotkeyPress` + `windowFocuses` counter -> RandomSequenceTests.
3. Request/parser test first -> CommandRequestTests, CommandParserTests, KokoCommandTests.
4. Resolver test first -> CommandResolverTests.
5. Engine test first -> EngineRequestTests; RandomEngineRun `focus` CLI draw -> EngineRandomSequenceTests.
6. Help, docs, skill, release gate; targeted checks.

## Prior art
- ActivatedTests `oneWorkspace()`/`twoWorkspaces()`; TwoDisplayDesk `launched()`/`focus(_:in:)`.
- CommandResolverTests `frontDesk()` + the `--window` cases (`sendWindow` to Workspace 3 makes the hidden case).
- EngineRequestTests "koko zone with a window key..." (read the key from `engine.state`).

## Risks
- The new random draw shifts every seed: guard counters must stay > 0 (tune only the new draw).
- `changed` comes from the revision key; focus touches none of it, so `false` holds by construction.

## Defaults taken
- Open point 1: verify gap accepted, no `focusedWindow` field.
- Usage texts: "focus needs a window key", "focus takes one window key: <a b>", "focus needs a window key of 1 or more: <v>"; `-3`, `--display`, `--window`, `--yes` give "unknown option for focus: <flag>".

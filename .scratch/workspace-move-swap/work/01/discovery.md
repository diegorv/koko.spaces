# Issue 01 discovery

## Files that change
- `Sources/KokoCore/Workspace/WorkspaceState+MoveWorkspace.swift:10-49`: new `moveWorkspaceToDisplay(from:to:)` beside `swapShownWorkspaces`; `moveShownWorkspace` (:17) calls it; both doc comments.
- `Sources/KokoCore/Events/Event.swift:85-92`: `case moveWorkspaceToDisplay(from:to:)`, comments of the hotkey and swap cases.
- `Sources/KokoCore/Workspace/WorkspaceState+Handle.swift:117-120`: the new case.
- `Sources/KokoCore/Displays/Display.swift`: `name: String?` (not saved, like `barTopInset`), filled by `LiveDisplayProvider.currentDisplays()` (`NSScreen.localizedName`).
- `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:55-57`: `display(otherThan:showing:)` comment.
- `Sources/KokoCore/Hotkeys/HotkeySettings.swift:40-60`: ⇧ defaults, doc comments.
- `Sources/KokoCore/Command/CommandResolver.swift:77-106`: move branch, new `resolveSwap`.
- `Sources/KokoCore/Command/CommandParser.swift:28,85-106`: `parseSwap`; `CommandRequest.swift:13-15,116-127,140,271`: `.swap` and `Command.swap`.
- `Sources/KokoCore/ReadModel/KokoCommand.swift:18,73-80`: usage line, two help paragraphs.
- `Sources/KokoPlatform/Engine/Engine+ReadModel.swift:29`: move gets a `refine` setting `workspace = .added`; new `.swap` case.
- `Sources/KokoPlatform/Engine/EventLogLine.swift:106,134`: log line, `isSwitch` false.
- Tests: `MoveWorkspaceTests`, `OtherAppMovesTests:299-348`, `ZoneSizeReportTests:379-391`, `CommandResolverTests:177-206`, `CommandParserTests`, `CommandRequestTests`, `KokoCommandTests`, `EngineRequestTests:922-1025`, `HotkeySettingsTests`, `HotkeyBindingTests`, `EngineHotkeyTests`, `SettingsCodecTests`, `EventLogLineTests`, `RandomEvents`, `RandomSequenceTests`, `RandomEngineRun`, `EngineRandomSequenceTests`.
- Docs, skill, smoke and e2e driver as the Issue's Docs list.

## Plan
1. Core rule test-first in `MoveWorkspaceTests` (steps 1-6), hotkey routed to it; the frame round-trip tests switch to `.swapShownWorkspaces`.
2. Hotkey defaults ⌃⌥⌘⇧→/← and their tests.
3. CLI: resolver move branch, `koko swap` end to end (parser, request, resolver, Engine, help), Engine tests incl. dry runs.
4. Random sequences: `displayMove` from `escapes`, `displayMoves` counter, `CLICommand.swap`.
5. `EventLogLine`, then docs, ADR-0014, smoke, e2e driver.

## Prior art to copy
- Swap guard test (`MoveWorkspaceTests` "swapping a display with itself…") for the move guard.
- `koko new`'s `refine` (`Engine+ReadModel.swift:65-72`) for `workspace: added`.
- `parseMoveWorkspace` / `resolveMoveWorkspace` for `swap`; `displaySwap` generator for `displayMove`.

## Defaults taken
- Display names: the core has none today. `Display` gains `name: String?` (not encoded, so `state.json` is unchanged), set by `LiveDisplayProvider`; the announce uses the display's key when it has no name (before the first observation after a relaunch, and in tests whose fixtures carry no names). Core and Engine move tests use named copies of the fixtures.
- `koko swap` already there: `changed: false` because no events. A refusal for a hidden workspace uses code `refused`, as `send`'s refusals.
- `workspaceMoves` (hotkey counter) now counts by the move predicate, the same as `displayMoves`.

## Risks
- Many hotkey tests change meaning; each changed test is listed in the Issue's Comments.
- A shared random-sequence guard dropping to zero: tune the generator's probability, never the seeds.

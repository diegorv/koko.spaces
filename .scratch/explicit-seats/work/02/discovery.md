# Issue 02 discovery

## Files that change
- `Sources/KokoCore/Workspace/WorkspaceState+Variants.swift:33-40,102-103`: `activateVariant` loses `gathers:` and step 5; the doc of step 3 ("the gather in step 5 would fill it") says an explicit gather would. `WorkspaceState+Relaunch.swift:38,96` drops `gathers: false`.
- `WorkspaceState+Seats.swift:137-185`: `gatherSeatedApps` splits into a pure `gatherPlan(intoWorkspaceAt:on:)` (the windows a gather would take, with their source workspace and zone) and the mutating gather that carries it out. New rule `gather(on: DisplayID)`: show all, or a display that shows no workspace, changes nothing.
- `Events/Event.swift:121`: new `case gather(on: DisplayID)`; `WorkspaceState+Handle.swift:133`, `KokoPlatform/Engine/EventLogLine.swift:122,159`.
- CLI: `CommandRequest.swift:54,221,371` `.variant(variant:display:gathers:isDryRun:ifRevision:)`, `gathers` defaulting to false, JSON key `gather` written only when true (as `zone --seat`); `CommandParser.swift:379-397` `--gather` (MutationFlags `acceptsGather`); `CommandResolver.swift:509-528` events `[.applyVariant, .gather]` and one message per planned window, read from a copy of the state after the `applyVariant`; `Engine+ReadModel.swift:99`; `KokoCommand.swift:32,161,190` help.
- Panel: `BuildMode/BuildModePanelModel.swift` `gatherable: Int` and `gatherLine`; `KokoSpaces/BuildModePanelView.swift` the line and a Gather button sending `.gather(on: model.display)`.
- Docs: `docs/spec/build-mode-and-templates.md:136,139,143`, `docs/spec/cli.md` (`koko variant`, `:489`, `:550`, `:807`), `skills/koko/SKILL.md:76`, `GLOSSARY.md:72` (Seat says a variant change gathers).

## Plan
1. Core test-first in `GatherTests`: each gather case becomes "the variant change alone gathers nothing, then `.gather(on:)` gathers as before"; new cases: `applyVariant`, `cycleVariant`, `deleteVariant`/`removeVariant` of the active variant gather nothing; `gather` in show all and on a display with no workspace changes nothing. Then the code.
2. `RandomEvents.gatherWhileBuilding` sends `.gather(on:)` instead of re-choosing the variant; `RandomSequenceTests` counts gathers on `.gather` and expects no variant change to move a window between workspaces.
3. CLI: `CommandParserTests` (`--gather`), `CommandRequestTests` (JSON), `CommandResolverTests` (events, messages), `EngineRequestTests` (`koko variant --gather` real and dry run: messages, `changed`, membership; without `--gather` nothing moves).
4. Panel: `BuildModePanelModelTests` for the count and line (0 when nothing is gatherable, N otherwise, 0 after the gather); the button by hand.
5. Docs and help; the Issue's Comments list the GatherTests cases that changed.

## Prior art
- `work/01` pattern for a boolean CLI flag: `zone --seat` (`MutationFlags.acceptsSeat`, `CommandRequest.zone(seats:)` encoded only when true, `CommandParserTests` zone rows, `EngineRequestTests."koko zone with a window key and --seat …"`).
- `GatherTests.desk(seats:)` builds the hidden-workspace desk; `BuildModePanelModelTests` seats-line case.

## Defaults taken
- One code path: a separate `Event.gather(on: DisplayID)` (not `Event.gather(workspace)`): gather snaps into the display's zones, so it needs the display, and `koko variant` already resolves one. The CLI sends `applyVariant` then `gather`.
- `--display` (explicit-cli 07 is not in).
- Messages: "gathered window <key> (<app>) from <workspace name>", one entry per window, after "Zone ids changed…"; computed by the resolver from `gatherPlan` on a copy of the state after `applyVariant` (the events run right after on the same state). The core gather emits no `.announce` (the HUD keeps one text, so per-window lines would hide all but the last).
- Panel: the line shows whenever the panel is open and a gather would move at least one window (a projection of the state, so it is there after choosing a variant and also before). Text "N windows of seated apps are in hidden workspaces"; for 1, "1 window of a seated app is in a hidden workspace".
- Taken zones in `activateVariant` step 3 still include seated zones, so the mapping does not change.

## Risks
- `RandomSequenceTests` `gathers > 0` relies on `gatherWhileBuilding` now drawing `.gather`.
- Multi-display: gather on fixture A only in core tests; not hand-checked on two monitors.

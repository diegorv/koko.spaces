# 01: move-workspace hides instead of swapping; koko swap is the explicit swap

**Status:** ready-for-agent

**Blocked by:** none

**What to build:** See `../spec.md`. `koko move-workspace <workspace> --display <dst>` stops swapping. A new `koko swap <workspace> --display <dst>` does today's swap, explicitly. ⌃⌥⌘→/⌃⌥⌘← keep swapping until Issue 02.

## The move rule (core)

A new event `Event.moveWorkspace(from: DisplayID, to: DisplayID)` and rule `WorkspaceState.moveWorkspace(from:to:)` in `Sources/KokoCore/Workspace/WorkspaceState+MoveWorkspace.swift`, beside `swapShownWorkspaces`:

1. Same display twice, or `from` showing no workspace (a display not connected included): no change, no effects.
2. `moved = desk.shown[from]`, `arriving = desk.shown[to]`. Ends the modes as a switch and a swap do: `desk.view = .normal`, `desk.buildDisplay = nil`, `namePrompt = nil`, `desktopClickDisplay = nil`.
3. `desk.shown[to] = moved`; `desk.previous[to] = arriving` (it was hidden, as a switch hides it, so ⌃⌥⌘B on `to` brings it back).
4. `from` gets, in this order:
   - the lowest-numbered hidden workspace whose number has `preferredDisplays[number] == from` (`lowestHiddenWorkspace(where:)`, `WorkspaceState+DisplayAssignment.swift`). `arriving` counts: it is hidden now.
   - else the lowest-numbered hidden workspace with no members (`lowestHiddenWorkspace(where: { $0.members.isEmpty })`),
   - else `mintWorkspace()` (`WorkspaceState+Switch.swift`), with no name prompt and no build mode.
   `desk.previous[from] = moved`, as a switch away from it would set.
5. `focusedDisplay = to`; returns `reassertEveryDisplay() + focusEffect(on: to)`. The re-assert parks `arriving`'s windows and restores the workspace shown on `from`. The workspace on `from` gets no focus.
6. `returning` is not touched. Placements are not rewritten (frames map onto the new display as today).

## The CLI

- `CommandResolver.resolveMoveWorkspace` (`Sources/KokoCore/Command/CommandResolver.swift`): the "another display shows it" branch sends `.moveWorkspace(from: source, to: display)` instead of `.swapShownWorkspaces`. Already on that display: no events. Hidden: `.switchTo(id, display:)` as today.
- New `koko swap <workspace> --display <display> [--dry-run] [--if-rev <revision>] [--json]`:
  - parser (`CommandParser.parseSwap`, `--display` required, as `move-workspace`), `CommandRequest.swap` with its encoding (`Command.swap = "swap"`), `CommandResolver.resolveSwap`, the Engine case in `Engine+ReadModel.swift` `reply(to:app:)`, and the help text in `Sources/KokoCore/ReadModel/KokoCommand.swift`.
  - Another display shows the workspace: `.swapShownWorkspaces(from: that, to: display)`. Already on that display: no events (`changed: false`). Hidden: `refused` (exit 4), message `workspace <n> is not shown on any display; use koko move-workspace`.
  - Reply `display` is the named display, `focusOnly: false`, as `move-workspace`.
- `Event.swapShownWorkspaces`'s doc comment says `koko swap` and ⌃⌥⌘→/⌃⌥⌘← (until Issue 02), not `koko move-workspace`.

## Tests first

Core (`Tests/KokoCoreTests/MoveWorkspaceTests.swift`, fixture A):
- MacBook shows 3, AW shows 1, no preferred displays, workspace 5 empty and hidden: move 3 to the AW → AW shows 3, MacBook shows 5, 1 is hidden and its windows parked, `previous[AW] == 1`, the AW is focused with 3's front member focused.
- Same, with `preferredDisplays[2] == MacBook` and 2 hidden: MacBook shows 2. With 2 and 4 both preferring the MacBook: 2 (lowest number).
- 1 prefers the MacBook: move 3 to the AW → MacBook shows 1 (the arriving workspace counts).
- No empty hidden workspace: a new workspace is minted with the lowest free number, and no name prompt opens.
- Three displays: the third is untouched.
- From show all and from build mode with the name prompt: both end, as for a swap.
- The same display twice and a display not connected: nothing changes.

Resolver and parser (`CommandResolverTests`, `CommandParserTests`, `CommandRequestTests`, `KokoCommandTests`):
- `move-workspace` resolves to `.moveWorkspace` for a workspace shown elsewhere; the existing "swaps, switches or does nothing" test is renamed and changed to the move.
- `swap`: shown elsewhere → `.swapShownWorkspaces`; already there → no events; hidden → `refused`; unknown workspace or display → the same codes and choices as `move-workspace`; `--display` required; `--help` works without the app.

Engine (`EngineRequestTests`): `koko move-workspace` writes the desk with the source display on the new workspace before the restores and replies with the destination; `koko swap` keeps the current swap test's expectations; a dry run of each moves nothing.

Random sequences (`RandomSequenceTests`, `EngineRandomSequenceTests`, `Support/RandomEvents.swift`, `Support/RandomEngineRun.swift`): add `.moveWorkspace` to the generated events and exhaustive switches; the invariants still hold.

`EventLogLine` (`Sources/KokoPlatform/Engine/EventLogLine.swift`): `moveWorkspace from <key> to <key>`; a test beside the swap's in `EventLogLineTests`.

Tests that change because the decision changed (not weakened): the `MoveWorkspaceTests`, `CommandResolverTests` and `EngineRequestTests` cases that assert `move-workspace` swaps. Each moves to `swap` or is rewritten for the move; list them in Comments.

## Docs

- New ADR `docs/adr/0014-move-hides-swap-is-explicit.md`, amending ADR-0010 and replacing daily-workflow-gaps Issue 02's "the two displays swap their workspaces" for the CLI.
- `docs/spec/cli.md` (`koko move-workspace`, a new `koko swap` section, the command table, the multi-display list), `docs/spec/displays.md` (the moving section and the "Multiple displays" bullet), `GLOSSARY.md` (Workspace move; new Workspace swap), `skills/koko/SKILL.md` (commands and rules: move hides, swap exchanges, pass both workspace and display), `e2e/src/fixtures/events.ts` and `e2e/src/oracles/events.test.ts` only if a log line they parse changes.

## Hand check (owner's Mac, arrangement A)

`koko move-workspace` and `koko swap` each once from the MacBook to the AW and back, with `koko state` after each. Not done yet.

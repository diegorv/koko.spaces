# Issue 10 discovery: send, delete and cycle act per display

Base: main at 478c324 (Issue 09 merged). Same shape as `work/09`: a rule that read `mainDisplay` now reads `targetDisplay`; what differs is listed here.

## Files that change

- `Events/Event.swift:49` `delete(WorkspaceID, display: DisplayID?)`; `Workspace/WorkspaceState+Handle.swift:74` resolves a display that is not connected to nil, then `targetDisplay` (as `switchToNumber` does).
- `+Delete.swift:11` `deleteDestination(of:on:)`: shown on any X → `previous[X]` if hidden, else lowest hidden; hidden → shown on the delete's display; prompt guard stays on `previous[main]`. `:34` `delete(_:on:)`: shown on X → `switchDesk(to:on: X)`; X ≠ the delete's display drops the focus and restores `focusedDisplay`. Hidden: normal view `reassertEveryDisplay()` (already maps into the shown display); show all: a new loop restoring each member whose display ≠ D into D (`frame(_:mappedOnto:)`).
- `+Send.swift:30` `sendFrontWindow`: source = `targetDisplay`; refusal `:42` goes; a target shown on E gets `.free(mapped, E)`, `display` E, `.shown(mapped)` and one `.restore`, in show all too; a hidden target keeps today's park at `parkingDisplay`.
- `+Cycle.swift:12`: `targetDisplay`'s workspace.
- `DeleteConfirmation/DeleteConfirmationModel.swift:14,23,28,37`: stores `shown` and `display` (`targetDisplay`); `isCurrent` compares `shown` and `deleteDestination(of:on: display)`; detail "stay" when shown anywhere or show all. `KokoSpaces/DeleteConfirmation.swift:21` sends `display: model.display`.
- `StatusMenu/StatusMenuModel.swift:192` rows use `targetDisplay`. `BuildModePanelModel` unchanged (count rule).
- Tests: every `.delete(x)` gains `display: nil`; `OtherDisplayWorkspaceTests` send and AW-delete refusals replaced (Comments name them); `MainDisplayReadsTests` delete/send/cycle test replaced by per-display ones; `MembersOnEveryDisplayTests` show-all delete now restores at once; new tests in `SendTests`, `DeleteTests`, `DeleteConfirmationModelTests`, `CycleZoneTests`, `StatusMenuModelTests`, `BuildModePanelModelTests`, `EngineDispatchTests`; `RandomEvents` send source = `targetWorkspace`, plus an `escapes` draw of a number shown on another display; `crossDisplaySends` counter.
- `scripts/smoke/displays.py`; `docs/spec/send-and-hotkeys.md`, `workspaces.md`, `displays.md`.

## Plan

1. Delete: event, destination, rule, model, menu rows, app call; tests first (fixture A desk like `FocusedDisplayTests.desk()`). Commit.
2. Send per display, tests first (SW-20 row, last window → `.activateKoko`, AW → hidden parks at AW corner, next observation keeps it, show all both kinds). Commit.
3. Cycle on the AW. Commit. 4. Replace the Issue 03 / Issue 09 tests. Commit.
5. Random draw + counter. Commit. 6. Engine dispatch test. Commit. 7. Smoke. 8. Spec docs. Targeted checks.

## Prior art

`FocusedDisplayTests.desk()`, `MainDisplayReadsTests.desk()`, `MembersOnEveryDisplayTests` (mapped frames, corners), `EngineEveryDisplayTests.launchedEngine`, `EngineDispatchTests` held calls.

## Defaults taken

- The delete's display is `targetDisplay` when the alert opens; the random generator and Engine tests send `display: nil`.
- A send to E makes the sent member E's workspace `lastFocused`, as a send to a hidden one does.
- Deleting the workspace shown on X ≠ D still ends show all, build mode and the prompt (`switchDesk`), as a switch on X does.
- The placement of members restored by a hidden delete keeps their own display (Issue 05); only the window's display becomes D.

## Risks

- A cross-display restore observed before it lands could look like a crossing back; the Engine's pending-move bookkeeping covers it (Engine test pins it).
- Random counters may shift with the new draw; raised only if one hits 0, said so in Comments.

# Issue 11 discovery: status menu, bar snapshot and koko state show every display

Base: main at 3416c04 (Issue 10 merged). Issue 09 (`work/09`) left the label, checkmarks, bar `active`, read model `activeWorkspace` and Rename… on the main display, pinned by `MainDisplayReadsTests` and `EngineEveryDisplayTests`; this Issue moves the first four to every display and Rename… to `targetWorkspace`.

## Files that change

- `Workspace/WorkspaceState.swift:57`: a new `displaysInReadingOrder` (main first, then by frame x, then y), shared by the three projections.
- `StatusMenu/StatusMenuModel.swift:154-157` the label (joined parts, number fallback, unnumbered shortening); `:174` `isChecked` for every shown workspace; doc comments `:10-12`, `:58-60`, `:64`, `:67`, `:120-122`.
- `BarSnapshot/BarSnapshot.swift`: `Display {id, frame, isMain, active}` and `Frame` of its own; `displays` in init (`:70`) and encoder (`:82-89`); doc `:57-59`.
- `ReadModel/ReadModel.swift`: `currentSchemaVersion` 2 (`:75`); `Display {id, isMain, frame, visibleFrame, activeWorkspace}` and `Frame`; `displays` replaces `activeWorkspace` (`:78-82`, `:87`, `:93`, `:128`); `Window.display` and `Zone.display`.
- `ReadModel/KokoCommand.swift:17` help text.
- `KokoPlatform/Engine/Engine+Rename.swift:4-9`: reads `state.targetWorkspace`.
- Doc comments only: `KokoSpaces/StatusMenuLabel.swift:5-6`, `KokoSpaces/StatusMenu.swift:13`, `:32-33`.
- Tests: `StatusMenuModelTests`, `BarSnapshotTests`, `ReadModelTests` (goldens), `EngineBarSnapshotTests`, `EngineMenuTests`; `MainDisplayReadsTests:83-95` and `EngineEveryDisplayTests:229-245` pin the interim main-display reads this Issue replaces, so they flip to the new behaviour (menu both displays, Rename… on the focused display; bar `active` and focus border stay on main).
- `scripts/smoke/kk.py:78-86` `shown_on` reads `snap()["displays"]`; module docstring `:10-13`.
- Specs: `docs/spec/menu-bar-and-login.md`, `docs/spec/bar-bridge.md` (`:19-24`, `:99`), `docs/spec/koko-state.md` (`:11-15`, `:55`).

## Plan

1. `displaysInReadingOrder` + StatusMenuModelTests (SW-20 two-display rows on fixtures A and B, number fallback, unnumbered "…", checkmarks, one display unchanged), then the model. Commit.
2. BarSnapshotTests golden with two displays, fixture B order, pre-launch `displays: []`; then BarSnapshot. Commit.
3. ReadModelTests goldens (two displays, distinct shown workspaces, a window and a zone on the second display); then ReadModel + help. Commit.
4. EngineBarSnapshotTests (switch on the AW: one write, one post, only the AW's `active` differs) and EngineMenuTests (Rename… after an AW activation, then a MacBook menu-bar `.down`); then `openRename`. Flip the two interim tests. Commit.
5. kk.py; specs. Commit. Targeted checks.

## Prior art

`EngineMenuTests` "a workspace row switches the focused display" (Engine on `OwnerDisplays.arrangementA`); `EngineEveryDisplayTests.launchedEngine`; `MainDisplayReadsTests.desk()`; the existing goldens in `BarSnapshotTests`/`ReadModelTests`.

## Defaults taken

- Label parts on two displays are "N Name" for a numbered workspace and "Name" for an unnumbered one (scope file, answer 7: "1 Dev | 2 Ai"). In the fallback, numbered parts are "N" and unnumbered parts share what is left of `labelLimit` (shorter parts first, the rest split evenly), each shortened to `prefix(n - 1) + "…"`. The "1 | Work…" in answer 14 is read as an illustration: the unnumbered part keeps as much of its name as fits, e.g. "1 | Overflo…".
- `displays[].active` / `activeWorkspace` is `null` for a display that shows no workspace (impossible after launch by invariant; kept so every key is present).
- Zones keep the state's display order (main first, as today); only `displays` uses the reading order.

## Risks

- Equal desks must encode to equal bytes: the order is computed, not taken from observation order, so a reordered observation does not change the bytes.
- `MainDisplayReadsTests` and `EngineEveryDisplayTests` assertions change: they pinned the interim behaviour the Issue removes, not weakened checks; the bar's `active` and the focus border assertions stay.
- A display change now writes and posts one more snapshot (intended, per the Issue); Engine tests that count writes use one static display, so no count should move.

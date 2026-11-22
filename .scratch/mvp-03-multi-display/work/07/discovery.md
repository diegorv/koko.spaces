# Issue 07 discovery: display changes keep each display's workspace

Base: main at 0c34c43 (Issue 06 merged). Same work pattern as `work/04` to `work/06`; only what differs is listed.

## Files that change (core)

- `Workspace/WorkspaceState+DisplayChange.swift:32-135` `adoptDisplays` rewritten: lost displays (stored order) put `shown` into `returning`; each survivor (new order) with an empty workspace takes the first untaken lost one (`previous` = its old one); interim re-key (`:39-44`) and interim hide (`:47-50`) removed. Windows keep a connected `display`, gone ones take main (`:75`). Frames: per display translate (same frame size) or map proportionally (size changed); gone display → main (`fromOldDisplays`). Arrangements: same configuration keeps layouts and zone placements (swap `:86-103` removed), free frames mapped per display; a stored configuration centres each free frame not on its own display on that display (gone display → main); seeding keeps connected displays' layouts and placements, copies a gone layout onto main when main has none, else turns its zone placements into free placements on main. Unplaced members get their window's display (`:131`).
- `:144-175` `reassertDeskOnNewDisplays`: per display, `assertDesk(on:everyWindow: true)` (restore every member wherever it is, park parked-or-shown windows of D whose workspace is hidden); show all ends; when `focusedWindow` was parked, ends with the switch's focus effect.
- `+Switch.swift:151-196` `assertDesk(on:)` gains the `everyWindow` flag; `focusEffect` (`:262`) becomes internal.
- `+DisplayAssignment.swift:9-22`: `returning[D]` taken whether or not it has members or is shown elsewhere; the display it is taken from shows its `previous` when hidden, else the rule; its `previous` becomes the taken one.
- Doc comments of `observe`, `relaunch`, `Desk`; `Observed`/`Relaunch` logic unchanged (gates already in place).

## Tests

- New `DisplayChangeKeepsWorkspacesTests.swift`, one test per criterion (fixtures A, B, lid closed, three displays built in the file).
- Replace in `DisplayChangeTests`: the three one-desk tests the Issue names, the two seeding tests, "coming back … unchanged", the show-all and button-down tests (effects change). `OwnerDisplayChangeTests` (Issue 02 re-key table, Issue 03 returning test, relaunch-after-lid tests), `DisplayAssignmentTests` step 1, `MembersOnEveryDisplayTests` doc + unplug/replug test (Issue 04 interim hide). `RandomSequenceTests`: guard counters `unplugHides`, `replugRestores`.
- Prior art: `OwnerDisplayChangeTests.ownerDesk`, `MembersOnEveryDisplayTests.desk`, `CrossingDisplaysTests` helpers.

## Defaults taken

- A lost workspace's windows park on main (their `display` becomes main), not on the survivor macOS moved them to: equal for every two-display case; three displays differ only when a non-main survivor holds them.
- "Parks nothing" on a same-displays change means no shown window parks; windows already parked are parked again at the moved park point, as today.
- Same frame size → translate by the frame origin shift; otherwise map visible frame to visible frame.
- A displaced display's `previous` becomes the workspace taken from it, as in a switch.

## Risks

- Many existing effect expectations shift; each replaced test is named in the Comments.
- Random seeds draw different events; guard counters must stay > 0.
- `unplug.py` and the manual check need the real Mac; only syntax-checked here.

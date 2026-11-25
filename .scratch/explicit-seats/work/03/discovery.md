# Issue 03 discovery

## Files that change
- `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:294-301`: the seated-newcomer path stops appending to `ruled` (which made `followAppRules` focus it and set `focusedDisplay`); it joins the seat's workspace and calls a new seat step whose effects go into `seated`.
- `Sources/KokoCore/Workspace/WorkspaceState+Seats.swift:87-135`: new `seatNewcomerAway(_:of:inWorkspaceAt:)`: the window takes the display that shows the workspace, `seatNewcomer(key, on:)` snaps it there (the restore), then `.announce("<app> opened in <workspace name> on <display name>")`. App name: `ObservedApp.name ?? bundle id` (as `zoneSizeLine`); display name: `Display.name ?? key` (as `moveWorkspaceToDisplay`). `seatingWorkspace` doc loses the focus wording.
- `Sources/KokoCore/Workspace/WorkspaceState+AppRules.swift:17-22`: the `followAppRules` doc no longer says a seated newcomer counts as a ruled one.
- Docs: `docs/spec/windows-come-and-go.md:34-51` and the multi-display bullet `:168`; `docs/spec/build-mode-and-templates.md:137` (Seating bullet).

## Plan
1. Test-first in `SeatsTests` ("A seat on the other display"): the both-directions test expects `[.restore, .announce(...)]`, no `.focus`, `focusedDisplay` unchanged, `lastFocused` of the seat's workspace untouched; displays named as in `MoveWorkspaceTests.namedA`, apps with a name. The button-down test and the two-windows test expect the announce instead of the focus. Then the code.
2. `AppRulesTests."an app rule wins over a seat in the workspace the other display shows"` stays as is (pins criterion 2); run it.
3. `EngineEveryDisplayTests."on arrangement A a seated app's new window opening on the AW2724HF is restored into its seat on the MacBook and focused"` becomes "… and not focused" (no `.focus` call).
4. Docs, then the Issue's Comments list the changed tests.

## Prior art
- `work/02` Comments format for "tests changed and why".
- `MoveWorkspaceTests.namedA` for named displays in an announce; `seatNewcomer` for the snap.

## Defaults taken
- The announce sits right after the restore in `apply`'s `seated` list (before the comeback's other moves); the misfit announce, when any, still comes last (two announces in one batch is possible, rare).
- A left-alone newcomer never reaches this path (`seatingWorkspace` excludes it), so no announce case for it.
- Several seated newcomers in one scan: only the first goes away (unchanged), so one announce.

## Risks
- macOS itself focuses the app's new window: the next observation's `takeFrontmostFocus` may then set `focusedDisplay` to the seat's display if the window stays frontmost. The Issue asks only that koko emits no focus effect and leaves `focusedDisplay` alone in this observation; whether the keyboard really stays on the opened display needs a hand check on two monitors (not done).
- Multi-display: core tests on fixture A, Engine test on arrangement A; not hand-checked on two monitors.

# Issue 01 discovery: saved arrangements say which workspace each display shows

## Files that change

- `Sources/KokoCore/SettingsWindow/SettingsWindowModel.swift`
  - :240 `SavedArrangementItem` gains `shown: [String]`, one `<slot>: <title>` line per slot.
  - :326 area: new `deletedWorkspaceTitle = "deleted workspace"`.
  - :455 init gains `workspaces: [Workspace] = []` (the state's workspaces, read by id).
  - :531 builds `shown` from the listing entry's `shown` (slot -> workspace id), slots sorted,
    which is the combination's order (`WorkspaceState.combination` sorts the slots).
    Title is `StatusMenuModel.title(number:name:)` of the workspace with that id now, else
    `deletedWorkspaceTitle`.
- `Sources/KokoSpaces/SettingsWindowView.swift` :42 passes `engine.state.workspaces`;
  :613 each saved row shows its `shown` lines under the combination (secondary text).
- `Tests/KokoCoreTests/SettingsWindowModelTests.swift` :569 section: new tests; the existing
  `SavedArrangementItem(...)` expectations at :618 gain `shown: []`.
- `docs/manual-checks.md` check 16: Expected names what each row lists.
- `docs/spec/menu-bar-and-login.md` (the Settings window's section, "Saved arrangements" part).

## Plan

1. Test first: `home` active, `Alienware,built-in` saved with workspace 1 on `Alienware` and 5
   on `built-in` -> row lists `Alienware: Workspace 1`, `built-in: Workspace 5`. See it fail.
2. Test first: renamed workspace -> `1 · Code`; deleted id -> `<slot>: deleted workspace`.
3. Model change, view, docs.

## Prior art

- The arrangements tests at `SettingsWindowModelTests.swift:569-660` (`arrangementsModel`, `saved`).
- Workspace titles: `SettingsWindowModel` init's `titles` (`StatusMenuModel.title`).

## Risks and defaults taken

- The listing's `shown` is keyed by workspace id, not number, so the model needs the
  workspaces themselves; `workspaceNames` is by number and stays as it is.
- An unnumbered workspace reads its name alone (`StatusMenuModel.title` with nil number).
- Lines are preformatted strings in the model, so the view only draws them.

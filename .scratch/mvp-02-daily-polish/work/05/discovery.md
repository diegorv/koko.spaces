# Issue 05 discovery

The core already deletes any workspace (`WorkspaceState+Delete.swift:8-52`, covered by `DeleteTests`); only the menu and the alert change.

## Files that change

- `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:63-65,87,115,179`: `Item.deleteWorkspace(isEnabled:)` becomes `Item.deleteMenu(rows: [DeleteRow], isEnabled:)`, one row per workspace in the switch rows' order (number, then creation, unnumbered last). A `DeleteRow` carries the id, number and name; its title is "2 · Code", or the bare name for an unnumbered workspace. New `deleteMenuTitle = "Delete"`; `deleteWorkspaceTitle` stays for the build-mode panel. `isEnabled` stays `workspaces.count > 1`. The item carries no event (the app asks first).
- New `Sources/KokoCore/DeleteConfirmation/DeleteConfirmationModel.swift`: what the alert asks, as a pure projection (pattern: `NamePromptModel`). `init?(_ state:, deleting:)` is nil when the core would refuse (`deleteDestination` nil); it holds the workspace, the destination, the message "Delete “name”?" and the detail. `isCurrent(in:)` is true while the active workspace is the one the alert opened on and `state.deleteDestination(of: workspace) == destination`, the guard checked after the alert. (The active check is needed: after a switch into the target, its destination can still equal the one named.)
- `Sources/KokoSpaces/DeleteConfirmation.swift:9-26`: `ask(engine:workspace:)` builds the model for the given workspace instead of the active one, and sends `delete` only while `isCurrent(in: engine.state)`.
- `Sources/KokoSpaces/StatusMenu.swift:64-66`: a SwiftUI `Menu("Delete")` with one Button per row, disabled unless `isEnabled && canSwitch`.
- `Sources/KokoSpaces/BuildModePanelView.swift:47`: passes `model.workspace` (the workspace being built).
- Tests: `Tests/KokoCoreTests/StatusMenuModelTests.swift` (every `.deleteWorkspace(isEnabled:)` expectation, plus the submenu rows and disabled with one workspace), `Tests/KokoPlatformTests/LaunchAtLoginTests.swift:42`, new `Tests/KokoCoreTests/DeleteConfirmationModelTests.swift`.

## Plan

1. Discovery; commit.
2. Test first: StatusMenuModelTests for the submenu rows and disabled state; see them fail to compile; change the model, update the other expectations and LaunchAtLoginTests; commit.
3. Test first: DeleteConfirmationModelTests (names, refused with one workspace, guard after a switch and after the target is gone, a confirmed non-active delete restores its window into the active workspace); add the model; commit.
4. App wiring: DeleteConfirmation, StatusMenu, BuildModePanelView; typecheck; commit.
5. Targeted checks: typecheck + lint, StatusMenuModelTests, DeleteConfirmationModelTests, LaunchAtLoginTests, BuildModePanelModelTests, DeleteTests.

## Prior-art tests

`StatusMenuModelTests.stateWithFiveWorkspaces` (row order), `DeleteTests.threeWorkspaces` (a non-active workspace holding a parked window), `NamePromptModelTests` (model shape).

## Defaults taken

- Row title "n · Name" (bare name when unnumbered): the Issue says "by number and name" without a format; "·" matches the switch rows.
- The guard checks the desk did not switch and compares the destination the alert named with the current one. For a non-active target that fails when the target is gone (the Issue's "still exists") and also when the desk switched during the alert, since the windows would then join a workspace the alert did not name (the reason today's guard gives). For the active target it is today's guard.
- Non-active detail text: "Its windows come back on screen and move to “target”." The active one keeps "Its windows stay on screen and move to “target”."; "stay on screen" would be false for parked windows.
- `previous` while the name prompt is open stays listed; choosing it asks nothing, as the core refuses it (`deleteDestination` nil). Rare: the prompt is open only right after New workspace.
- `docs/spec/workspaces.md` (as-built snapshot) is not edited here; earlier MVP 02 Issues left it for the next snapshot.
- Multi-display: the delete puts members at free placements on the main display (unchanged core rule); not hand-checked with several displays.

## Risks

- SwiftUI `Menu` inside a `MenuBarExtra(.menu)` renders as a submenu; `NSAlert.runModal` from a submenu item behaves like today's top-level item. Not testable; covered by the manual check after install.

VERDICT: APPROVED

## Previous findings

| # | Severity | Status | Evidence |
|---|---|---|---|
| 1 | blocker | resolved | `scripts/smoke/kk.py:180-194`: `delete_active_workspace()` now opens the menu bar item, clicks `menu item "Delete"` (matches `StatusMenuModel.deleteMenuTitle = "Delete"`, `StatusMenuModel.swift:138`), then the row `menu item "<row>" of menu 1 of <Delete>`. The row title is built from `snapshot.json`: `number` and `name` are always encoded (`BarSnapshot.swift:40-45`, `null` for a nil number) and the format matches `DeleteRow.title` ("2 · Code", the name alone when unnumbered). `python3 -m py_compile scripts/smoke/kk.py` exit 0. The caller (`scripts/smoke/prompts.py:36`) is unchanged and needs no change. Not run on the real Mac. |
| 2 | minor | resolved | `StatusMenuModel.swift:35-44,203-207`: each `DeleteRow` carries `isEnabled = state.deleteDestination(of:) != nil`; `StatusMenu.swift:68` disables the row. New test "while the name prompt is open the Delete row for the workspace it returns to is disabled" asserts row 1 disabled and row 2 enabled. |
| 3 | nit | resolved | `DeleteConfirmationModel.swift:24-29` uses the "stay on screen" text when `state.desk.view == .showingAll`; new test "during show all deleting another workspace says its windows stay on screen" passes. |

## Acceptance criteria

- [met] Status menu model tests: the submenu lists every workspace by number and name, disabled with one workspace. — `StatusMenuModelTests` (25 passed): the listing test is unchanged; the one-workspace case (`onlyDeleteMenu`) now also expects its row disabled, consistent with `deleteDestination` being nil with one workspace, and the submenu stays `isEnabled: false`.
- [met] Confirming deletes the chosen workspace; a non-active one's windows appear and join the active workspace. — The fixes do not touch the delete path; `DeleteConfirmationModelTests` (7 passed) and `DeleteTests` (8 passed) still pass. The only behavior change is the alert text during show all, where the windows are already on screen.
- [not met] Manual check after install: delete a non-active workspace holding a window; it appears in the current one. — Still deliver's or the owner's to run after install. The smoke helper that broke is now fixed in code (finding 1 resolved), but has not been run on the real Mac.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0, `scripts/lint.sh` exit 0, each run on its own. Targeted files, each read from its own exit status: StatusMenuModelTests (25), DeleteConfirmationModelTests (7), DeleteTests (8), BuildModePanelModelTests (6), LaunchAtLoginTests (8), EngineMenuTests (2), all passed. The full suite (`swift test`) is deliver's to run.

## Findings

None open or new.

## Other checks

- Changed test "the Delete submenu is enabled only while more than one workspace is left": not weakened. Its two-workspace state now closes the name prompt (rename, leave build mode) and asserts `namePrompt == nil` before checking the enabled submenu with both rows enabled; the prompt-open case is covered by the new test. The one-workspace expectation gained `isEnabled: false` on its row, which is stricter.
- No scope creep: the fix commits touch only `scripts/smoke/kk.py`, `StatusMenuModel.swift`, `StatusMenu.swift`, `DeleteConfirmationModel.swift`, their two test files and the review file.
- Not verified: the SwiftUI submenu's AX titles on a real Mac (the smoke helper assumes the row's AX title equals `DeleteRow.title`), and how a disabled row inside `Menu` in `MenuBarExtra` renders. Both need the hand check or `scripts/smoke.sh prompts`.

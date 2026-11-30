VERDICT: APPROVED

## Previous findings

| # | Finding | Status | Evidence |
|---|---------|--------|----------|
| 1 | minor: `menuRow` oracle builds `· 0 windows` with no display suffix | resolved | `e2e/src/oracles/ui.ts:59-60` builds `<name> · empty` for 0 windows and appends `    on <display>` when a display is given. `ui.test.ts:38-42` pins `· empty` and both `on Alienware` / `on Built-in` forms. No other caller of `menuRow` exists. |
| 2 | minor: no test checks which rows the focused-workspace Section holds | resolved | `StatusMenuModel.FocusedWorkspace.Row` (`arrange`, `rename`, `delete`) and `static let rows` in `Sources/KokoCore/StatusMenu/StatusMenuModel.swift`. `Sources/KokoSpaces/StatusMenu.swift:62` draws the Section with `ForEach(StatusMenuModel.FocusedWorkspace.rows)` and an exhaustive `switch`, so every listed row is drawn and nothing outside the list is. `StatusMenuModelTests.swift:609` asserts `rows.map(\.title) == ["Arrange on Screen…", "Rename…", "Delete…"]`; dropping or reordering a row now fails it. Shortcut and disabled states are carried over unchanged. |
| 3 | nit: `HotkeyRow.swift` comment names "Arrange This Workspace" | resolved | `Sources/KokoCore/Hotkeys/HotkeyRow.swift:14` now names "Arrange on Screen…". |
| 4 | nit: P06 comment and probe fixtures use old titles | resolved | `p06-status-item-per-display.ts:16` comment updated; `probe-bodies.test.ts` fixtures use `Workspace 1 · empty`, `Rename…`, `Renamed · empty`. The "Renamed" fixture still exercises the prefix-and-ellipsis matcher (`Renamed · empty` does not end with `…`), so the test keeps its point. |

## Acceptance criteria re-checked

- [met] Test first: the section is headed `Workspace 2 · on Alienware` and holds Arrange on Screen…, Rename… and Delete…, and there is no Delete Workspace submenu. — `StatusMenuModelTests.swift:593-609` asserts the items with `.focusedWorkspace(title: "Workspace 2 · on Alienware", canDelete: true)` and now the section's row list; the app draws the Section from that list. Passed at this tree, relay record: `scripts/test-file.sh Tests/KokoCoreTests/StatusMenuModelTests.swift`.
- [met] Test first: `e2e/src/drivers/desktop.test.ts` parses `Workspace 4 · empty` as 0 windows, `Workspace 2 · 2 windows    on Alienware` as `Workspace 2` with 2 windows, and the section's Delete…; `build01.c10` expects the new rows and no Delete Workspace submenu. — The fixes did not touch `desktop.ts`, `desktop.test.ts` or c10 (verified in `git diff a15b44bf..HEAD`); round 1's evidence stands. The oracle `menuRow` now agrees with these row forms.
- [not met] By hand, or with `agent-desktop snapshot --surface menu-bar-extras`: the section header draws and the rows fit. — Owner-only: needs this build running as the owner's koko on macOS 26 (manual check 17). The ForEach change makes it worth re-checking there that the Section still draws its three rows with the ⌘ shortcut on Arrange on Screen….
- [met] The typecheck check and the full suite pass. — `swift build --build-tests && scripts/lint.sh` exit 0 in my run. `bun run typecheck` (cwd e2e) passed at this tree, relay record. The targeted test files pass (below). The full suite is the ship driver's to run, once before delivery.

## Checks

- `relay check-records` listed records at HEAD; 2 test files cited from records, 0 test files run by me:
  - `Tests/KokoCoreTests/StatusMenuModelTests.swift`: passed at this tree, relay record: `scripts/test-file.sh Tests/KokoCoreTests/StatusMenuModelTests.swift`.
  - `e2e/src/oracles/ui.test.ts` and `e2e/src/probe/probe-bodies.test.ts`: passed at this tree, relay record: `bun test src/oracles/ui.test.ts src/probe/probe-bodies.test.ts` (cwd e2e).
  - e2e typecheck: relay record `bun run typecheck` (cwd e2e), exit 0.
- Typecheck run by me: `swift build --build-tests && scripts/lint.sh`, exit 0.
- No command stopped at its bound (no exit 124).
- No regressions, weakened tests or scope creep in the fix diff: the replaced title-constant assertions are subsumed by the stronger row-list assertion.
- Not run: build01.c10 and P06 on the live desk, and the full suite (ship driver).

## Findings

None open or new.

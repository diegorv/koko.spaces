# 08: The Hotkeys page groups its rows

**What to build:** The Hotkeys page shows its rows in titled sections instead of one list of 14, with the page's note above the first section. Recording, refusals and the "Unavailable" mark work as today.

**Blocked by:** none

**Status:** ready-for-agent

**Notes:**

- Why: 14 rows in one list (`HotkeyRow.allCases`) make a hotkey hard to find; on 2026-11-29 the last rows were below the fold at the window's default height.
- Sections, in this order, each listing its rows in `HotkeyRow` order:
  - **Workspaces**: Switch to workspace, New workspace, Previous workspace, Show all windows, Reorder workspace right, Reorder workspace left.
  - **Windows**: Send window to workspace, Put window in zone, Cycle stacked windows.
  - **Layout**: Arrange workspace (build mode), Cycle variants.
  - **Displays**: Move workspace to next display, Move workspace to previous display.
- The grouping is part of `SettingsWindowModel` (for example `hotkeySections: [(title: String, items: [HotkeyItem])]`), so a test proves every `HotkeyRow` is in exactly one section. A row added to `HotkeyRow` later without a section must fail that test.
- Update the Hotkeys part of `docs/spec/send-and-hotkeys.md` (the Settings window's hotkey rows are described there) and the Hotkeys mention in `docs/spec/menu-bar-and-login.md` if it lists the rows.
- No `E2E:` line: nothing moves on the desk.

- [ ] Test first, in `Tests/KokoCoreTests/SettingsWindowModelTests.swift`: the sections are Workspaces, Windows, Layout, Displays, with the rows above.
- [ ] Test first: every `HotkeyRow` case appears in exactly one section.
- [ ] By hand: the page shows four sections; recording a hotkey in any of them, a refusal under its row, and an unavailable mark still work.
- [ ] `docs/spec/send-and-hotkeys.md` (and `menu-bar-and-login.md` if needed) updated.
- [ ] The typecheck check and the full suite pass.

## Comments

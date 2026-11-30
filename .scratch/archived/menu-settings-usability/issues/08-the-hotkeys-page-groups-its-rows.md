# 08: The Hotkeys page groups its rows

**What to build:** The Hotkeys page shows its rows in titled sections instead of one list of 14, with the page's note above the first section. Recording, refusals and the "Unavailable" mark work as today.

**Blocked by:** none

**Status:** resolved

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

- [x] Test first, in `Tests/KokoCoreTests/SettingsWindowModelTests.swift`: the sections are Workspaces, Windows, Layout, Displays, with the rows above.
- [x] Test first: every `HotkeyRow` case appears in exactly one section.
- [ ] By hand: the page shows four sections; recording a hotkey in any of them, a refusal under its row, and an unavailable mark still work.
- [x] `docs/spec/send-and-hotkeys.md` (and `menu-bar-and-login.md` if needed) updated.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-29, branch `issue/08-the-hotkeys-page-groups-its-rows`: docs(menu-settings-usability): Issue 08 discovery; test: the Hotkeys page's rows are grouped in four sections; feat: SettingsWindowModel groups the hotkey rows in sections; feat: the Hotkeys page shows its rows in titled sections; docs: the Hotkeys page's sections in the send-and-hotkeys spec; docs(menu-settings-usability): Issue 08 review; docs: Hotkeys note sits above its first section; docs(menu-settings-usability): Issue 08 re-review 2. Deliver: no findings to fix. Tests: exit=0 at aa432f6f (log /Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github.worktrees/test-logs/menu-settings-usability/08-deliver.log). Reviews: round 1: CHANGES_REQUESTED (.scratch/menu-settings-usability/work/08/review.md, by claude); round 2: APPROVED (.scratch/menu-settings-usability/work/08/review-2.md, by claude).

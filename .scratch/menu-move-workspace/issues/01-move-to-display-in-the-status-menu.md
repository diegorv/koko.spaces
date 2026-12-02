# 01: The status menu's workspace section moves its workspace to another display

**What to build:** the status menu's workspace section (the workspace the target display shows, headed "Dev · on Alienware") gains a **Move to Display** submenu. It lists every other connected display by name. Choosing one is a workspace move, exactly as ⌃⌥⌘⇧→/⌃⌥⌘⇧← and `koko move-workspace` do it (`moveWorkspaceToDisplay(from:to:)`, ADR-0014). The workspace goes to that display, and the workspace that display showed is hidden (⌃⌥⌘B there brings it back). The display it left shows a hidden workspace that prefers it, else a hidden empty one, else a new one. The HUD says "<display> now shows <name>", with " (new)" when that workspace was minted.

Today a workspace moves between displays only from the CLI (`koko move-workspace`, `koko swap`) or with ⌃⌥⌘⇧→/⌃⌥⌘⇧←, and `docs/spec/menu-bar-and-login.md` (The action items, in order) says the moves "have no menu item". The owner wants to do it from the menu.

## Decisions (owner, 2026-12-02)

1. **Where.** The status menu only, in the workspace section, as a submenu. The Settings window's Workspaces page keeps "Shown on" as read-only text; a picker there is not part of this Issue.
2. **What.** Move only. No swap row: `koko swap` stays CLI-only, and a swap is never the side effect of a move (ADR-0014).

## Defaults (chosen while writing the Issue; the owner may overrule them before the build)

- **Rows.** One row per connected display other than the section's display, in reading order (`displaysInReadingOrder`), each titled the way the section header names a display (`state.displayTitle`).
- **Place.** The submenu comes after Arrange on Screen… and before Rename….
- **One display.** With one connected display the submenu is absent, not disabled: there is nowhere to move to.
- **Trust.** Disabled while not trusted (`canSwitch`), like Arrange on Screen… and Delete…: a move parks and restores windows.
- **No shortcut drawn.** ⌃⌥⌘⇧→/⌃⌥⌘⇧← name a direction, not a display, so no row shows them.
- **Source fixed when drawn.** Each row carries the section's display as the source of the move, so the move acts on the workspace the header names. The menu can be drawn before the Engine handles the pointer-down that opened it (the open point in `docs/spec/menu-bar-and-login.md`, Multiple displays), and a row that read the focused display at click time could move a different workspace from the one shown.
- **Modes.** As the hotkey: the move ends show all, and ends build mode and the name prompt when the source or the destination is the build display.

## Notes

- The core already does the work: `Event.moveWorkspaceToDisplay(from:to:)` (`Sources/KokoCore/Events/Event.swift:139`), handled in `WorkspaceState+Handle.swift:197`. The menu only has to send it.
- Follow the `.arrangeWorkspace` pattern in `Sources/KokoCore/StatusMenu/StatusMenuModel.swift`: an `Item` case that is never a row of its own, drawn inside the section, whose `action` is the event. For example, `Item.moveWorkspace(from: DisplayID, to: DisplayID)` with `action` `.moveWorkspaceToDisplay(from:to:)`, and `FocusedWorkspace` gaining the section's `display` and its `destinations` (id and title). `FocusedWorkspace.rows` gains the submenu's row.
- `Engine.choose(_:)` sends the event through `Engine.send(_:)`, the same call `HotkeyService` makes for ⌃⌥⌘⇧→ (`HotkeyService.swift:140`), so the move's `.announce` effect reaches the HUD (`EffectDispatcher.swift:204`) with no new code. The Engine test below checks it.
- `Sources/KokoSpaces/StatusMenu.swift` draws the submenu as a SwiftUI `Menu` inside the section, as the profile submenu is drawn.
- Lines that become false (as of cce79dd9; discovery re-checks them): `docs/spec/menu-bar-and-login.md:63-67` (the section's rows), `:82` ("the workspace moves to the next and previous display … have no menu item"), `:90` (the items disabled while not trusted), `:203-204` (Multiple displays); `GLOSSARY.md:174-175` (Workspace move lists its triggers). Discovery also greps `docs/spec/` and `skills/koko/SKILL.md` for other lists of the move's triggers (`move-workspace`, `⌃⌥⌘⇧→`).
- A move can mint a workspace on the display it left. With two displays and no spare hidden workspace, each menu move adds one. That is the move's rule today (ADR-0014), not something this Issue changes.

**Files:** Sources/KokoCore/StatusMenu/StatusMenuModel.swift, Sources/KokoSpaces/StatusMenu.swift, Tests/KokoCoreTests/StatusMenuModelTests.swift, Tests/KokoPlatformTests/EngineMenuTests.swift, docs/spec/menu-bar-and-login.md, GLOSSARY.md, docs/manual-checks.md

**Blocked by:** none

**Status:** ready-for-agent

Multi-display status: the whole behaviour exists only with two or more displays. The tests below use fixture A (two displays) and three displays. Nothing here has been checked by hand. The move itself (workspace-move-swap Issue 01) is still "to be hand-checked on arrangement A" in `docs/spec/cli.md`, so the first hand check of this Issue is also the first recorded hand check of a move.

- [ ] Core test, written first and seen failing, in `Tests/KokoCoreTests/StatusMenuModelTests.swift`: on fixture A with the AW2724HF focused, the section's Move to Display lists one display, the MacBook, titled as the header titles displays; with the MacBook focused it lists the AW2724HF.
- [ ] Core test: with three displays the submenu lists the two other displays in reading order.
- [ ] Core test: with one connected display the section has no Move to Display, and its other rows are unchanged.
- [ ] Core test: a destination's item carries `.moveWorkspaceToDisplay(from: <the section's display>, to: <that display>)`, and the model's `canSwitch` is false while not trusted.
- [ ] Engine test, in `Tests/KokoPlatformTests/EngineMenuTests.swift`: on fixture A, choosing the AW2724HF's section's Move to Display → MacBook moves the AW2724HF's workspace to the MacBook, hides the MacBook's, and announces on the HUD what the AW2724HF now shows.
- [ ] `docs/spec/menu-bar-and-login.md` and `GLOSSARY.md` describe the submenu; no line says the move has no menu item.
- [ ] `docs/manual-checks.md` gains check 25 with the steps below.
- [ ] The typecheck (`swift build --build-tests && scripts/lint.sh`) and the full suite pass.

E2E: displays-01

Hand check: 25 in `docs/manual-checks.md`, which this Issue adds. displays-01 drives the move with ⌃⌥⌘⇧→/⌃⌥⌘⇧←, so it guards the move but not the menu row; the menu row is checked by hand.

## Manual checks

- Setup: arrangement A (MacBook and AW2724HF), trusted. Note what each display shows with `koko state`, and keep one hidden empty workspace (`koko new --name check25-empty --display <the AW2724HF's key>`, then switch the AW2724HF back).
- Open the menu from the AW2724HF's menu bar. Expected: the section is headed "<the AW2724HF's workspace> · on <its name>", and its Move to Display submenu lists only the MacBook, by the name the header uses.
- Choose the MacBook. Expected: the AW2724HF's workspace and its windows are on the MacBook. The MacBook's previous workspace is hidden. The AW2724HF shows check25-empty (or a hidden workspace that prefers it), and the HUD says "<the AW2724HF's name> now shows check25-empty".
- Press ⌃⌥⌘B with the MacBook focused. Expected: the MacBook's hidden workspace comes back.
- Click nowhere else, then open the menu from the MacBook's menu bar. Expected: the section names the MacBook's workspace and the submenu lists the AW2724HF (the draw-time open point).
- Close the lid, so the AW2724HF is the only display, and open the menu. Expected: no Move to Display. Open the lid.
- Clean up: put each display's workspace back with `koko move-workspace`, `koko switch --display`, or the menu, and delete check25-empty and any workspace a move minted, from the Settings window's Workspaces page.
- Record what the menu, the HUD and the desk showed after each step, in this Issue's Comments.

## Comments

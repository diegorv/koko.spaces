# 04: Rename… names the workspace it renames

**What to build:** The status menu's Rename… item reads `Rename "<name>"…` with the name of the workspace it will rename: the one the target display shows (the focused display, else the main one). With no such workspace (before the first launch while untrusted) it stays `Rename…`.

**Blocked by:** none

**Status:** ready-for-agent

**Notes:**

- Why: with two displays, or with the menu opened from the menu bar of the display that is not focused, the item gives no hint of which workspace the prompt will open for. `Engine.openRename()` already picks the target display's workspace; the title only has to say which.
- The workspace is `state.targetDisplay` and `state.shownWorkspace(on:)`, as `Engine+Rename.swift` reads them; take the title from the same state the model already gets, so the title and the prompt never disagree.
- Quotes: the macOS menu convention uses typographic quotes (`“` `”`), as Finder's `Rename “file”…`. Use them in the constant.
- `StatusMenuModel.Item.rename` gains the title (for example `.rename(title: String)`), like `.saveArrangement(title:isEnabled:)`.
- e2e: `e2e/src/probe/probes/p06-status-item-per-display.ts` and its tests in `e2e/src/probe/probe-bodies.test.ts` find the item by the exact name `Rename…`. Match it by its prefix `Rename` and its ellipsis instead, and keep the tests passing.
- Update the Rename… line of `docs/spec/menu-bar-and-login.md`.
- No `E2E:` line: nothing moves on the desk.

- [ ] Test first, in `Tests/KokoCoreTests/StatusMenuModelTests.swift`: with Workspace 2 shown on the target display the item reads `Rename “Workspace 2”…`; with a workspace named `Code` it reads `Rename “Code”…`; with two displays it names the target display's workspace.
- [ ] Test first: with no workspace shown (the untrusted pre-launch state) it reads `Rename…`.
- [ ] The e2e probe matches the new title; `cd e2e && bun test` passes.
- [ ] By hand: the menu shows the shown workspace's name, and the prompt opens for that workspace.
- [ ] `docs/spec/menu-bar-and-login.md` updated.
- [ ] The typecheck check and the full suite pass.

## Comments

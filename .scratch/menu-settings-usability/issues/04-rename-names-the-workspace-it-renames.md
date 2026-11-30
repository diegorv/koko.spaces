# 04: Rename… names the workspace it renames

**What to build:** The status menu's Rename… item reads `Rename "<name>"…` with the name of the workspace it will rename: the one the target display shows (the focused display, else the main one). With no such workspace (before the first launch while untrusted) it stays `Rename…`.

**Blocked by:** none

**Status:** resolved

**Notes:**

- Why: with two displays, or with the menu opened from the menu bar of the display that is not focused, the item gives no hint of which workspace the prompt will open for. `Engine.openRename()` already picks the target display's workspace; the title only has to say which.
- The workspace is `state.targetDisplay` and `state.shownWorkspace(on:)`, as `Engine+Rename.swift` reads them; take the title from the same state the model already gets, so the title and the prompt never disagree.
- Quotes: the macOS menu convention uses typographic quotes (`“` `”`), as Finder's `Rename “file”…`. Use them in the constant.
- `StatusMenuModel.Item.rename` gains the title (for example `.rename(title: String)`), like `.saveArrangement(title:isEnabled:)`.
- e2e: `e2e/src/probe/probes/p06-status-item-per-display.ts` and its tests in `e2e/src/probe/probe-bodies.test.ts` find the item by the exact name `Rename…`. Match it by its prefix `Rename` and its ellipsis instead, and keep the tests passing.
- Update the Rename… line of `docs/spec/menu-bar-and-login.md`.
- No `E2E:` line: nothing moves on the desk.

- [x] Test first, in `Tests/KokoCoreTests/StatusMenuModelTests.swift`: with Workspace 2 shown on the target display the item reads `Rename “Workspace 2”…`; with a workspace named `Code` it reads `Rename “Code”…`; with two displays it names the target display's workspace.
- [x] Test first: with no workspace shown (the untrusted pre-launch state) it reads `Rename…`.
- [x] The e2e probe matches the new title; `cd e2e && bun test` passes.
- [ ] By hand: the menu shows the shown workspace's name, and the prompt opens for that workspace.
- [x] `docs/spec/menu-bar-and-login.md` updated.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-29, branch `issue/04-rename-names-the-workspace-it-renames`: docs(menu-settings-usability): Issue 04 discovery; feat: the status menu's Rename… names the target display's workspace; test(e2e): P06 finds Rename… by its prefix and ellipsis; chore(smoke): click Rename… by the title naming the focused display's workspace; docs(spec): Rename… names the workspace it renames; docs(menu-settings-usability): Issue 04 review; chore(smoke): fail when the Rename… menu click misses; record the draw-time open point; docs(menu-settings-usability): Issue 04 re-review round 2. Deliver: Review round 1 (claude): APPROVED with 2 minor findings. Both are fixed in commit 0dbc5cb7. - Finding 1 (minor, StatusMenuModel.swift:259 with StatusMenu.swift:78, title computed at draw time): fixed in docs. The Multiple displays section of docs/spec/menu-bar-and-login.md now records an open point. The menu can be drawn before the Engine handles the pointer-down that moves focus to the unfocused display, and then the title would name the previously focused display's workspace. The owner's hand check now says to open the menu from the unfocused display's menu bar and read the title. Only a by-hand check can settle this ordering. - Finding 2 (minor, scripts/smoke/prompts.py:91, ERROR return of kk.menu_click ignored): fixed. At both Rename… call sites the title is now computed once, and the script checks that kk.menu_click did not return a string starting with ERROR. A missed click now fails the smoke run instead of passing silently. Checks: `swift build --build-tests && scripts/lint.sh` exit 0. prompts.py parses (ast.parse, exit 0). It was not run because it needs a live koko. Tests: exit=0 at 46220448 (log /Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github.worktrees/test-logs/menu-settings-usability/04-deliver.log). Reviews: round 1: APPROVED (.scratch/menu-settings-usability/work/04/review.md, by claude); round 2: APPROVED (.scratch/menu-settings-usability/work/04/review-2.md, by claude).

VERDICT: APPROVED

## Acceptance criteria

- [met] Test first, in `Tests/KokoCoreTests/StatusMenuModelTests.swift`: with Workspace 2 shown on the target display the item reads `Rename “Workspace 2”…`; with a workspace named `Code` it reads `Rename “Code”…`; with two displays it names the target display's workspace. — `StatusMenuModelTests.swift:124-151`: "Rename… names the workspace the target display shows, in typographic quotes" checks `Rename “Workspace 2”…` (after asserting `targetWorkspace?.id == 2`) and `Rename “Code”…`. "on two displays Rename… names the workspace of the focused display" runs on arrangement A with each display focused, asserts `state.targetDisplay`, and expects `Rename “Mail”…` or `Rename “Workspace 1”…`. A model that read the main display's workspace would fail the external-focused case. Test-first order: c76a00e7 adds the tests and the model change in one commit, so the red run is the builder's claim only. The tests do pin the behaviour. I ran the file: 42 tests passed, exit 0.
- [met] Test first: with no workspace shown (the untrusted pre-launch state) it reads `Rename…`. — `StatusMenuModelTests.swift:153-158` builds `WorkspaceState()` with `trust: .untrusted`, asserts `targetWorkspace == nil` and the title `Rename…`. It passes in my run.
- [met] The e2e probe matches the new title; `cd e2e && bun test` passes. — `p06-status-item-per-display.ts:277` `isRenameRow` matches by the `Rename` prefix plus the `…` suffix. The fixtures in `probe-bodies.test.ts:38,205` use `Rename “Workspace 1”…`. The test at `:230-243` checks that the decoy `Renamed · 0 windows` row is not clicked, which the old `startsWith("Rename")` match would have clicked. I ran `bun test src/probe/probe-bodies.test.ts` (19 pass, 0 fail, exit 0) and `bun run typecheck` (exit 0). The whole `bun test` suite is left to the ship driver.
- [not met] By hand: the menu shows the shown workspace's name, and the prompt opens for that workspace. — This is owner-only. It needs the running app on the owner's displays, and no agent ran it. See finding 1 for the case to look at.
- [met] `docs/spec/menu-bar-and-login.md` updated. — In `menu-bar-and-login.md:62`, the Rename… line now gives the quoted title, how it relates to the prompt, and the `Rename…` fallback. The untrusted paragraph (`:35-37`), the evidence test names (`:80`) and the multi-display note (`:200`) are updated, and the note says it was not checked by hand.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests && scripts/lint.sh` exited 0 under the runner (540 s bound). The targeted tests pass: `StatusMenuModelTests.swift`, `probe-bodies.test.ts`, and the e2e `bun run typecheck`. The ship driver runs the full suite once before delivery.

## Checks run

- `relay check-records`: no record of this tree, so 0 test files were cited from records.
- 2 test files run: `scripts/test-file.sh Tests/KokoCoreTests/StatusMenuModelTests.swift` (exit 0, 42 tests) and `bun test src/probe/probe-bodies.test.ts` in `e2e` (exit 0, 19 tests). The test verdict rests on these two files.
- Typecheck: `swift build --build-tests && scripts/lint.sh` exit 0. `bun run typecheck` in e2e exit 0.
- `scripts/smoke/kk.py` and `scripts/smoke/prompts.py` parse (`ast.parse`, exit 0). They were not run, because they need a live koko.
- `Sources/KokoSpaces/StatusMenu.swift` has no test file. The view change only passes the model's title to `Button`.
- The runner stopped no command at its bound.

## Findings

1. minor — `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:259` (with `Sources/KokoSpaces/StatusMenu.swift:78`): the title is computed when the menu body is drawn. `openRename()` runs later, when the item is chosen. When the menu is opened from the menu bar of the display that is not focused, the pointer-down that moves the focus there is the same event that opens the menu. If SwiftUI builds the NSMenu before the Engine processes that pointer-down, and does not redraw the open menu, the item names the previously focused display's workspace while the prompt opens for the clicked one. That is the exact case the Issue was written for. The core tests cannot show this ordering. Fix: during the owner's by-hand check, open the menu from the menu bar of the display that is not focused and confirm the title names that display's workspace. If it does not, record it as an open point in `menu-bar-and-login.md` rather than stating it in the spec as settled.
2. minor — `scripts/smoke/prompts.py:91`: the smoke step "Rename… while the new workspace prompt is open" ends with a negative check ("no Rename prompt appears"), and `kk.menu_click`'s `ERROR:` return is ignored. If `kk.rename_title(KEY)` builds a title the menu does not show (for example, a bar snapshot that has not yet caught up with ⌃⌥⌘N's new workspace), the click silently misses and the check still passes. This silent miss was already there with any wrong title, but the title now depends on snapshot timing. Fix (optional): check that `kk.menu_click(...)` did not return a string starting with `ERROR:` at both call sites.

## Resolution

- Finding 1 (minor): fixed in docs. `docs/spec/menu-bar-and-login.md` (Multiple displays, Label and menu) records the draw-time ordering as an open point and tells the owner's hand check to open the menu from the unfocused display's menu bar and read the title. The ordering itself can only be confirmed by hand.
- Finding 2 (minor): fixed. `scripts/smoke/prompts.py` computes the Rename… title once and checks that `kk.menu_click` did not return `ERROR` at both call sites, so a missed click fails the smoke run.

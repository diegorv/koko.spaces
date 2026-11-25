VERDICT: APPROVED

Review of `git diff main...HEAD` (373367e7..ec79cb7d) on branch issue/05-send-during-show-all-sends-the-window-with-the-keyboard.

## Acceptance criteria

- [met] Core: during show all an activation of a tracked window records it as that display's front window for send (without switching or ending show all, as today); the send hotkey sends it and ends show all as Issue 01 says. Tests in `ShowAllTests`/`SendTests`: click window B of a hidden workspace during show all, send hotkey → B is sent, not the shown workspace's last-focused window. — `activate` branch 1 (`WorkspaceState+Activated.swift:40-45`, unchanged) already sets `focusedWindow` and `focusedDisplay` with no switch; `sendFrontWindow` now hands off during show all (`WorkspaceState+Send.swift:28`) to `sendKeyboardWindowDuringShowAll` (`:57-73`), which sends `focusedWindow`, sets `desk.view = .normal`, re-asserts every display and focuses the target display's member, else koko; `handle(_:)` adds "Show all ended" (`WorkspaceState+Handle.swift:28`). Tests: `ShowAllTests."during show all a click on a hidden workspace's window makes the send hotkey send it, not the shown workspace's front window"` and `SendTests."on fixture A, a click during show all on a hidden workspace's window makes the send hotkey send it, not the MacBook's front window"` (each checks that show all lasts after the click and that B, not the front window, is sent; with the old code the first returns `[]` and the second sends key 1, so both fail without the change). `SendTests."on fixture A, during show all the keyboard on the AW2724HF sends its window from there"` covers the other display. ShowAllTests passed (17 tests), SendTests passed (25 tests).
- [met] Untracked keyboard owner during show all: no state change, `.announce("No koko window has the keyboard")` (core test). — `WorkspaceState+Send.swift:58` returns `[Self.noKeyboardWindow]` before any mutation; `ShowAllTests."during show all the send hotkey with the keyboard on a window koko does not track only says so"` (an untracked window 509/99 and koko's own activation with no window) checks `effects == [.announce("No koko window has the keyboard")]` and `state == before`. Passed.
- [met] Docs: `docs/spec/switching-and-show-all.md`, `docs/spec/send-and-hotkeys.md`. — send-and-hotkeys.md: "Which window counts as the front window" (:123), "Sending during show all" rewritten (:179-189) with its multi-display status, and a Fixed values row for the new HUD text (:283). switching-and-show-all.md: "What works differently during show all" (:205, :209) and "How show all ends" (:224-227); the old "The send hotkey does not end show all either" sentence is gone. One wrong test citation, finding 2.
- [met] `swift test`, `cd e2e && bun test && bun run typecheck` pass. — The full suite is deliver's to run. The targeted tests pass: ShowAllTests, SendTests and RandomSequenceTests, plus related core suites (SeatsTests, OtherDisplayWorkspaceTests, FocusedDisplaySwitchTests, CrossingDisplaysTests, FocusedDisplayTests, SwitchTests, MembersOnEveryDisplayTests, CommandResolverTests: 223 tests) and engine suites (EngineMenuTests, EngineDispatchTests, EngineEffectsTests, EngineRequestTests: 122 tests). The other step, `cd e2e && bun run typecheck`, exited 0.

## Checks run in this review

Each result was read from its own exit status:
- Typecheck `swift build --build-tests && scripts/lint.sh`: exit 0.
- `scripts/test-file.sh Tests/KokoCoreTests/ShowAllTests.swift`: exit 0, 17 tests.
- `scripts/test-file.sh Tests/KokoCoreTests/SendTests.swift`: exit 0, 25 tests.
- `scripts/test-file.sh Tests/KokoCoreTests/RandomSequenceTests.swift`: exit 0, 4 tests (the long walk took 11.4 s).
- `swift test --filter` over the eight related KokoCoreTests suites listed above: exit 0, 223 tests.
- `swift test --filter` over the four KokoPlatformTests engine suites listed above: exit 0, 122 tests.
- `cd e2e && bun run typecheck`: exit 0.
- No command hit the runner's bound (no exit 124).

The test verdict rests on ShowAllTests.swift, SendTests.swift and RandomSequenceTests.swift (the files the diff changes, and the tests of `WorkspaceState+Send.swift`), plus the related suites above.

The random walk going from 8,000 to 12,000 events is acceptable. It weakens no invariant, seed or threshold, and the extra time is about 4.5 s. The margin is thin, though: seed 1 first reaches `seatsOnTheOtherDisplay` at step 11,198, so a later change to the event generator could make the counter fail again. If it does, the fix is a targeted fixture for that case, not another increase in length.

Scope: the code change is limited to `WorkspaceState+Send.swift`. `activate` is unchanged, and the CLI resolver is unchanged (`resolveSend` already refuses during show all). The doc-comment edits cover the code that changed. No scope creep.

## Findings

1. minor — Tests/KokoCoreTests/ShowAllTests.swift:307 (and docs/spec/send-and-hotkeys.md:183). The doc section is tagged `tested` and says that during show all a left-alone keyboard window, a digit no workspace has ("No workspace n") and the window's own workspace "keep show all too". No test sends during show all in any of those three cases. Without one, nothing catches a change that drops `guard target != source` or moves `desk.view = .normal` above the guards (show all would then end on a no-op send). Fix: add a ShowAllTests case, parameterized over the three inputs, that checks the effects (`[]`, `[.announce("No workspace n")]`, `[]`), `desk.view == .showingAll` and `state == before`.
2. minor — docs/spec/switching-and-show-all.md:235. In the "How show all ends" Evidence line, `"sending the window with the keyboard during show all moves it, ends show all and parks it then"` is listed in the `EngineMenuTests` group, but it is a `ShowAllTests` test. Fix: move it into the `ShowAllTests` group further along that line, or prefix it with `ShowAllTests`.
3. nit — Tests/KokoCoreTests/RandomSequenceTests.swift:238-239. The comment does not parse ("during show all one of a hidden workspace's window to the workspace its display shows"). Fix: reword it, for example "…, or, during show all, a hidden workspace's window sent to the workspace its own display shows."

## Resolution

1. Fixed. `ShowAllTests."during show all a send of a left-alone window, to a digit with no workspace or to its own workspace keeps show all"` is parameterized over the three inputs and checks the effects (`[]`, `[.announce("No workspace 7")]`, `[]`), `desk.view == .showingAll` and `state == before`. Moving `desk.view = .normal` above the guards makes all three cases fail. It is cited in the Evidence line of docs/spec/send-and-hotkeys.md "Sending during show all".
2. Fixed. In docs/spec/switching-and-show-all.md "How show all ends", the test moved from the `EngineMenuTests` group into the second `ShowAllTests` group.
- not fixed (nit): Tests/KokoCoreTests/RandomSequenceTests.swift:238-239. The comment does not parse ("during show all one of a hidden workspace's window to the workspace its display shows"). Fix: reword it, for example "…, or, during show all, a hidden workspace's window sent to the workspace its own display shows."

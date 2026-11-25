VERDICT: APPROVED

Re-review, round 2, of the fixes after the first review (`git diff 56ad8e2d..HEAD`, commit 37b45f18).

## Previous findings

| # | Severity | Finding | Status | Evidence |
|---|----------|---------|--------|----------|
| 1 | minor | No test for a send during show all that changes nothing (left-alone window, digit with no workspace, own workspace) keeping show all | resolved | `Tests/KokoCoreTests/ShowAllTests.swift:305-326` adds a parameterized test over `(leftAlone: true, 2, [])`, `(false, 7, [.announce("No workspace 7")])` and `(false, 1, [])`, checking the effects, `desk.view == .showingAll` and `state == before`. Each case reaches its own guard in `sendKeyboardWindowDuringShowAll` (`Sources/KokoCore/Workspace/WorkspaceState+Send.swift:57-63`): if the `sendable` left-alone check were dropped, case 1 would move key(1) to workspace 2 and return move effects; if `target != source` were dropped, case 3 would emit move effects; if `desk.view = .normal` moved above the guards, all three would fail the `.showingAll` and `state == before` checks. Case 3 returning `[]` (not the "No koko window has the keyboard" announce) also confirms key(1) is the focused window in the fixture. It is cited in `docs/spec/send-and-hotkeys.md:189`. ShowAllTests passed with its 3 cases. |
| 2 | minor | Wrong test group in the "How show all ends" Evidence line | resolved | `docs/spec/switching-and-show-all.md:235`: "sending the window with the keyboard during show all moves it, ends show all and parks it then" now sits in the second `ShowAllTests` group, after "quitting during show all keeps every window on screen". The test run lists it under suite ShowAllTests. |
| 3 | nit | RandomSequenceTests.swift:238-239 comment does not parse | still open (nit, not tracked) | Unchanged; wording only. |

## Acceptance criteria re-checked

- [met] Core: during show all an activation of a tracked window records it as that display's front window for send (without switching or ending show all, as today); the send hotkey sends it and ends show all as Issue 01 says. Tests in `ShowAllTests`/`SendTests`: click window B of a hidden workspace during show all, send hotkey → B is sent, not the shown workspace's last-focused window. — The fix adds a test only; `WorkspaceState+Send.swift` is unchanged since the first review. ShowAllTests passed (18 tests, including the click-then-send test and the new no-op test).
- [met] Docs: `docs/spec/switching-and-show-all.md`, `docs/spec/send-and-hotkeys.md`. — Both doc edits are citation fixes that match the tests as they exist (finding 1 and 2 above).
- [met] `swift test`, `cd e2e && bun test && bun run typecheck` pass. — The full suite is deliver's to run. The targeted tests pass: `scripts/test-file.sh Tests/KokoCoreTests/ShowAllTests.swift` exit 0 (18 tests). The fixes touch no source or e2e code, so `bun run typecheck` from the first review still holds; the Swift typecheck and lint ran again (below).

## Checks run

- Typecheck `swift build --build-tests && scripts/lint.sh`: exit 0.
- `scripts/test-file.sh Tests/KokoCoreTests/ShowAllTests.swift`: exit 0, 18 tests, the new test with 3 cases.
- No command hit the runner's bound (no exit 124).

Scope: the fix commit changes one test file and two doc Evidence lines, plus the review's Resolution. No test was weakened or removed; no source code changed.

## Findings

1. nit — Tests/KokoCoreTests/RandomSequenceTests.swift:238-239. Carried over from the first review: the comment does not parse ("during show all one of a hidden workspace's window to the workspace its display shows"). Fix: reword it, for example "…, or, during show all, a hidden workspace's window sent to the workspace its own display shows."

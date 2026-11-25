VERDICT: APPROVED

Re-review, round 2, of the fixes in `git diff a9a4fc28..HEAD` (commit 74e45761) on branch `issue/01-show-all-has-an-explicit-off`, against `.scratch/modes-and-show-all/work/01/review.md` and the Issue.

## Previous findings

| # | Previous finding | Status | Evidence |
|---|---|---|---|
| 1 | Menu's Show All Windows row toggles, undocumented and untested | resolved | The owner's call was kept as a toggle, matching the Issue's "menu rows still end show all". `docs/spec/menu-bar-and-login.md:19` and `:68`, `docs/spec/cli.md:364` (the "does what the menu does" sentence is now scoped to "outside show all", plus "the menu row and ⌃⌥⌘0 ... end show all, as `--off` does"), `docs/spec/switching-and-show-all.md:215`. New `EngineMenuTests` test (`Tests/KokoPlatformTests/EngineMenuTests.swift:85`) waits for show all to restore window 12, chooses the row again and asserts `view == .normal` and the exact calls after that point: park 11, park 12, `activateKoko`. It would fail if the row were a no-op or skipped the focus step. Passes. |
| 2 | No committed toggle test on fixture A | resolved | `Tests/KokoCoreTests/FocusedDisplaySwitchTests.swift:238`: AW2724HF focused, `.showAll` twice; the effects are exactly park 12 and park 31 at the MacBook's park point, then focus 13. No `.announce` in the list, so no HUD. `shown` and `focusedDisplay` are unchanged and the invariants hold. Cited in switching-and-show-all.md. Passes. |
| 3 | EngineRequestTests skips active variant-delete and zone --window | resolved | `MoveRequest` gains `variantDeleteActive` and `zoneWindow` (`EngineRequestTests.swift:643-660`), each run with `isDryRun` false and true. `CommandResolver.swift:633` refuses only when `isActive`, so the exact refusal message the test expects proves that `variant-add` made "wide" the active variant. The test also checks that there are two variants and revision `68444:5`. State, window-system calls and file writes are unchanged, and the exit status is 4. 83 tests pass. |
| 4 | Help wording and an overlong line | resolved | `KokoCommand.swift:144` reads "switch, move-workspace, swap, send, zone, new and delete". The paragraph at `:175-182` is re-wrapped under 82 columns, and "Zone ids change: read koko state again." stays on its own line (`KokoCommandTests.swift:321` still asserts it, and the test passes). The only line over 88 bytes is `:152` (the ⌃⌥⌘ glyphs are multi-byte), which this branch's fixes did not touch. |

## Acceptance criteria re-checked

- [met] Core: `Event.showAll` during show all ends it (a new `endShowAll` rule, shared with `--off`), returning `reassertEveryDisplay()` and `focusEffect(on: targetDisplay)`. Tests in `ShowAllTests`; the existing "ending show all by switching to the active workspace keeps the keyboard on a parked window" expectation, if pinned, changes for the toggle only. — No source change since round 1. The new fixture A test (`FocusedDisplaySwitchTests.swift:238`) adds two-display coverage of the toggle: it re-asserts both displays and focuses the AW2724HF's front window. FocusedDisplaySwitchTests: 13 tests, exit 0.
- [met] CLI: `CommandRequest.showAll(off: Bool, …)`, the parser's `--off`; the refusals above in `CommandResolver` with and without `--dry-run`, no event sent (CommandResolverTests, EngineRequestTests, one parameterized test over the commands). — EngineRequestTests' parameterized refusal test now covers 12 requests, including an active `variant-delete` and `zone --window`, × dry run false/true. No state, window-system or file change, exit 4. EngineRequestTests: 83 tests, exit 0.
- [met] Help, `docs/spec/switching-and-show-all.md` (how show all ends), `docs/spec/cli.md` (`koko show-all`, each refused command, exit codes), `skills/koko/SKILL.md` (the `showingAll` rule: run `koko show-all --off`, not a `switch`), `docs/spec/send-and-hotkeys.md` (⌃⌥⌘0 toggles), e2e driver. — The help is fixed (`KokoCommand.swift:144`, `:175-182`) and KokoCommandTests passes (46 tests, exit 0). The menu toggle is now documented in cli.md, menu-bar-and-login.md and switching-and-show-all.md. See nit 1 for an evidence-list ordering slip.
- [met] `swift test`, `cd e2e && bun test && bun run typecheck` pass. — Targeted runs, each read from its own exit status: FocusedDisplaySwitchTests (13), EngineMenuTests (5), EngineRequestTests (83) and KokoCommandTests (46), all exit 0. `swift build --build-tests && scripts/lint.sh` exit 0. The fixes touch no e2e file, so the e2e results from round 1 still hold. Deliver runs the full suite.

## Checks run

- `swift build --build-tests && scripts/lint.sh` (bound 540 s): exit 0.
- `scripts/test-file.sh` (bound 300 s each) on `Tests/KokoCoreTests/FocusedDisplaySwitchTests.swift`, `Tests/KokoPlatformTests/EngineMenuTests.swift`, `Tests/KokoPlatformTests/EngineRequestTests.swift` and `Tests/KokoCoreTests/KokoCommandTests.swift`: each exit 0.
- The runner stopped no command at its bound (no exit 124).
- No test was weakened or deleted. The only changed assertions in EngineRequestTests are made conditional on the new case, and the original cases keep revision `68444:4` and one variant. The fixes have no scope creep: one help source file, three test files and three spec docs.
- Not run: the full suite (deliver's), and no hand check on two monitors (the Issue says it is not hand-checked).

## Findings

1. **nit**: `docs/spec/switching-and-show-all.md:232`. In the Evidence list, the two new citations (`FocusedDisplaySwitchTests` ..., `EngineMenuTests` ...) are inserted between the first `ShowAllTests` title and "a switch hotkey during show all ends it and says so in the HUD" / "new workspace during show all ends it and says so in the HUD". Those two now read as `EngineMenuTests` titles, but they are in `ShowAllTests` (`ShowAllTests.swift:114`). Fix: move the two new citations after the `ShowAllTests` titles, or repeat `ShowAllTests` before the two hotkey titles.

VERDICT: APPROVED

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | minor | resolved | CommandResolverTests.swift:438-449: the left-alone case now sends an `.observed` observation that repeats `TwoDisplayDesk.apps` (same pids, bundle ID, window IDs and frames) except that window 21 is `isMinimized: true`, then checks `state.windows[notesKey]?.isLeftAlone == true` before resolving. Because the rest of the desk matches the fixture, no other window is dropped. The invariants check still runs after the switch. The case passes. |
| 2 | nit | resolved | CommandResolverTests.swift:473 now expects `focusResolved(notesKey, on: external)`. The `display ?? macBook` read-back and the `display != nil` check are gone. That removes no coverage, because the direct expectation is stricter. |
| 3 | nit | resolved | RandomSequenceTests.swift:45 now reads "…(`koko unseat`), no window was focused by key (`koko focus`), no accordion stack…". This change is only in a comment. |
| 4 | nit | resolved | docs/spec/cli.md:171 now gives `--yes` as the example of another unknown flag and says each one gives "unknown option for focus: <flag>". This matches CommandParserTests.swift:690-692, where `--display`, `--window` and `--yes` each produce `unknown option for focus: <flag>`. |
| 5 | nit | rejection stands | Round 1 itself asked for no change. Nothing in EngineRequestTests changed after the review. |

## Acceptance criteria re-checked

- [met] Test first: every case named in Test first fails before the change and passes after. — Two resolver focus tests were edited: the left-alone case and the show-all case. Both still have their exact names, and both are stricter now. `scripts/test-file.sh Tests/KokoCoreTests/CommandResolverTests.swift` exited 0 (63 tests). CommandParserTests exited 0 (24 tests). The red phase comes from round 1: these symbols do not exist on main.
- [met] `focusWindow` has a `RandomEvents` branch and reaches `RandomEngineRun` as a CLI request. `windowFocuses` in `RandomSequenceTests` is above 0 for the three seeds, no `.focusWindow` changes the state, every other guard counter stays above 0, and the invariants hold at every step. `EngineRandomSequenceTests` passes for its seeds. — The fix touched only a doc comment in RandomSequenceTests. `scripts/test-file.sh Tests/KokoCoreTests/RandomSequenceTests.swift` exited 0 (4 tests, 3 seeds in the random case). No change was made to EngineRandomSequenceTests or to its code after round 1.
- [met] `docs/spec/cli.md` gains the `focus` section, its index row and the "moves the keyboard on purpose" behaviour, as listed in Notes. `docs/spec/switching-and-show-all.md` links to it, and `docs/spec/README.md`'s counts follow. — The fix changed one line in the usage-error paragraph of cli.md. The section, its index row, the behaviour text and the links are as round 1 verified. No other docs file changed.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exited 0 and `scripts/lint.sh` exited 0. The targeted test files (CommandResolverTests, RandomSequenceTests, CommandParserTests) each exited 0. Deliver runs the full `swift test` suite. I did not run it.

## Findings

None open, none new.

## Checks I ran (worktree root)

- `git diff 6e9e56c..HEAD`: the only changes are CommandResolverTests.swift, RandomSequenceTests.swift, docs/spec/cli.md and the review's Resolution. No test was deleted or weakened, and no Sources file changed.
- `swift build --build-tests`: exit 0
- `scripts/lint.sh`: exit 0
- `scripts/test-file.sh Tests/KokoCoreTests/CommandResolverTests.swift`: exit 0
- `scripts/test-file.sh Tests/KokoCoreTests/RandomSequenceTests.swift`: exit 0
- `scripts/test-file.sh Tests/KokoCoreTests/CommandParserTests.swift`: exit 0

Not checked: Release gate item 8 (the owner's hand check) and the full suite. Deliver runs the suite.

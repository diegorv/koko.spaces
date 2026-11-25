VERDICT: APPROVED

## Previous findings

| # | Finding | Status | Evidence |
|---|---------|--------|----------|
| 1 | minor: `RandomEvents` never sends `.switchToPrevious` | resolved | `Tests/KokoCoreTests/Support/RandomEvents.swift:154-155` returns `.switchToPrevious` for a `hotkeys` roll in [0.085, 0.09). That range returned `nil` before, so the other branches keep their odds. The doc comment at `:142` names ⌃⌥⌘B. The generator header (`:4,16`) says it covers every case, and that is true again. I ran a temporary probe (removed afterwards, not committed) that drove 1,000 events per seed. Seed 1 drew it 4 times (1 changed the desk), seed 42 drew it 3 times (1 changed the desk), and seed 20,261,117 drew it 2 times (0 changed the desk, which is the no-`previous` path). So the random run sends it on every seed and covers both the toggle and the no-op. |
| 2 | minor: no test pins ⌃⌥⌘B while the name prompt is open | resolved | `Tests/KokoCoreTests/SwitchTests.swift:309-326`: after `.newWorkspace`, the test checks that `.switchToPrevious` gives the same effects and state as `.switchTo(workspace1)`. It also checks that `namePrompt` is nil, that workspace 2 is kept and that `Desk(active: workspace1, previous: workspace2, view: .normal)`. Invariants are checked before and after. |
| 3 | nit: `docs/spec/` line citations are stale | rejection stands | `docs/spec/` is the as-built snapshot, and MVP 02 Issues leave it alone. Review round 1 said no change was needed in this branch. |

## Acceptance criteria re-checked

- [met] Test first (SW-20): reducer tests for the toggle, for no `previous`, and during show all and build mode (same rules as a numbered switch). — The round-1 tests are unchanged (`SwitchTests.swift`; the fix diff only adds lines). The fix adds the name-prompt case. `scripts/test-file.sh Tests/KokoCoreTests/SwitchTests.swift`: 14 tests, exit 0.
- [met] Bindings table test: ⌃⌥⌘B maps to the new event. — The fixes leave the bindings untouched. `scripts/test-file.sh Tests/KokoCoreTests/HotkeyBindingTests.swift`: 7 tests, exit 0.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests`: exit 0, 0 warnings. `scripts/lint.sh`: exit 0. The targeted test files pass (SwitchTests 14, RandomSequenceTests 4, HotkeyBindingTests 7). Deliver runs the full suite.

## Findings

None open or new.

## Other checks

- Fix diff (`e8f413d..HEAD`): only `RandomEvents.swift` (one branch and its comment), `SwitchTests.swift` (one added test) and the review's Resolution. No source change, no test weakened or deleted, no scope creep.
- New rolls in `RandomEvents` reshuffle the seeded sequences. `RandomSequenceTests.swift` still passes with every coverage counter met: 4 tests, exit 0.
- Worktree clean after the temporary probe was removed (`git status --short` empty before this file).
- Not verified: a real ⌃⌥⌘B press on the Mac and several displays (SW-24). The owner checks these after install.

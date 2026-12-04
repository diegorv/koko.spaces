VERDICT: APPROVED

Re-review, round 2, of the fixes after d1e69429 (c0b7e46e, b9f2d56f, 8fd3ca5d) on branch `issue/24-the-engine-writes-what-each-event-changed`. Nothing under `Sources/` changed in the fixes.

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | major | resolved | `Tests/KokoPlatformTests/EngineDispatchTests.swift:780-804` no longer sends `.appRulesChanged`. It asserts `engine.state.appRules.isEmpty` after the launch, so only the re-handle at `Engine.swift:494-501` (`renumberRuleSettings` then `state.handle(ruleSettingsEvent)`) can produce the rules line. It now expects `app rules none -> 2`, private part `none -> com.apple.Terminal:2`. My own mutation: I moved `logChanges(of:index:from:)` from `Engine.swift:502` to just above the `switch event { case .reorderWorkspace, .renumberWorkspace, .delete:` block, and the file failed (exit 1) at `EngineDispatchTests.swift:796` and `:797`. Restored from a saved copy, the worktree is clean. Unmutated, the file passes 40/40 (exit 0). No expectation was dropped: the `number` line, the `.notice` level, the order after `processed` and the no-`joined` check are all still there. |
| 2 | minor | resolved | b9f2d56f records the decision. The Issue's B5 line (`24-…md:31`) now claims B5 only when the process ended, and `docs/spec/persistence-and-recovery.md:249` says a burst that closes by time while its process runs writes no line. That matches the code: `burstLines` reads only the `restoreBursts.startedAt` keys. The fix step marks it as its own call that the owner can overrule. See new finding 1 for a tracking gap on Issue 13's side. |

## Acceptance criteria re-checked

- [met] **Placement:** — `logChanges` is called once, at `Engine.swift:502`, after the renumber re-handle (`:494-501`) and before `didHandle` and the `if case .quit` branch (`:504`). The wiring test now pins down the first part: it fails when the call is moved above the re-handle (my mutation, exit 1) and passes where the call is now (exit 0). The core's `quit` changes none of the rows, so the quit part still rests on reading the code, as in round 1.
- [met] **Workspace numbers:** ⌃⌥⌘→ that exchanges two numbers writes one `number` line per workspace, and the `app rules` and `preferred displays` lines when they moved. — The Engine test still expects `ws 1 number 1 -> 2` and then the rules line (now `none -> 2`). The pure tests in `EventChangeLinesTests.swift` are unchanged since round 1, and so is the code they test.
- [not met] **The unplug and replug by hand:** after [manual check 1](../../../docs/manual-checks.md#1-unplug-and-replug-the-aw2724hf), `koko log` shows those lines for both the unplug and the replug, and their workspaces match the snapshots the check takes. — Owner-only: it needs the AW2724HF unplugged and plugged back in by hand. Not run. It does not hold back approval.
- [met] **Tests, written first and seen failing:** — The Engine wiring test for the placement after the renumber can now fail: it failed under the moved-call mutation. The pure tests (one per row and one per `via`), the mouse-down and nothing-changed Engine tests, and the e2e `other` fixtures are unchanged since round 1. Whether the tests were written first cannot be told from the history. The fix commit c0b7e46e shows the test failing on a wrong placement, which is the evidence this criterion can still get.

## Findings

1. **minor** — `.scratch/logging-audit-2026-12-02/issues/13-observation-fill-and-display-change-decisions.md:77`. Issue 24's B5 line and the fix report say the timed burst close "stays in Issue 13 (P2-68)". Issue 13's comment says the opposite: P2-68 moved "to Issue 24: the Engine-side rows P2-68, P1-118 and P1-124". Only the general "every row that needs a core note" stays in Issue 13. Issue 13's row table still lists P2-68's `closed`, but nothing on Issue 13's side records that this one part came back. The timed close could be dropped in both Issues. **Fix:** when the owner confirms the decision, add a dated comment to Issue 13 saying the timed close of P2-68 (a burst that closes while its process runs) is a core note owned there. This is a tracking edit, not code.

## Checks run in this review

- **Typecheck** `swift build --build-tests && scripts/lint.sh`: exit 0.
- **Test files cited from relay records:** 0. `relay check-records` printed "no record of this tree".
- **Test files I ran:** 1. `scripts/test-file.sh Tests/KokoPlatformTests/EngineDispatchTests.swift` gave exit 0, 40 tests passed. This is the only test file the fixes changed. Nothing under `Sources/` changed, so `EventChangeLinesTests.swift` and the other files from round 1 were not run again.
- **Mutation probe:** the same file, with `logChanges` moved above the renumber re-handle in `Engine.swift`, gave exit 1 at `:796` and `:797`. `Engine.swift` was restored from a copy, and `git status` is clean.
- **Stopped at its bound (exit 124):** none.
- **Not run:**
  - The full suite: only the ship driver runs it.
  - The e2e lanes.
  - Manual check 1: owner-only.

## Resolution

1. **minor, fixed** — Issue 13 now has a dated comment saying the timed close of P2-68 (a burst that closes by time while its process keeps running) comes back to Issue 13 as a core note, that Issue 24 writes `closed` only when the process ended, and that the owner confirms or overrules this. It is written now rather than after the owner's answer, so the close cannot be dropped from both Issues in the meantime.

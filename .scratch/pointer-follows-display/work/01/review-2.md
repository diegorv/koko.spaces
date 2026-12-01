VERDICT: APPROVED

Re-review, round 2, of the fixes in 9ca126dc (`git diff 9485a981..HEAD`) in the worktree for Issue 01.

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | minor | resolved | `EffectDispatcher.swift:227-232` calls `eventLog.log(EventLogLine.movePointer(skipped: true))` before the early return and `movePointer(skipped: false)` after `warpPointer`. `EventLog.log`'s default level is `.default` (notice, `EventLog.swift:23`), which the events file records, the same call the dropped-park lines use. `EventLogLine.movePointer(skipped:)` (`EventLogLine.swift:96-101`) is tested in `EventLogLineTests`. `persistence-and-recovery.md` lists the line under "Event log" and among the kept `.notice` lines; `switching-and-show-all.md:76` names both lines. Leaving the point out of the line agrees with the spec's rule that event lines hold no frame. As the fix report says, no test checks that the dispatcher writes the line. The dropped-park lines are tested the same way (text only), so this follows the project's pattern and is not a new finding. |
| 2 | nit | resolved | `docs/spec/displays.md:337` reads "moves the keyboard and the mouse pointer there and no window". |
| 3 | nit | partly open | `WorkspaceState+Handle.swift:5-8` is rewrapped correctly. In `Effect.swift` the rewrap moved the overflow to the end: line 10 is now 110 columns (`/// with the saved workspaces it skipped; the Engine shows an announcement at once wherever it sits.`). See finding 1. |

## Acceptance criteria re-checked

- [met] Platform test with fakes: the dispatch skips the move when the pointer is already on the target display. — The fix changed `EffectDispatcher.movePointer`, but only by adding log calls; the early return and the warp are unchanged. `EngineEveryDisplayTests` "a switch to the workspace the other display shows moves the pointer there, unless it is there already": I ran `scripts/test-file.sh Tests/KokoPlatformTests/EngineEveryDisplayTests.swift`, exit 0, 19 tests.
- [met] `docs/spec/switching-and-show-all.md` describes the pointer move in the section above. — `switching-and-show-all.md:76` still describes the move and now names both log lines, linking to the Event log section. The Evidence at `:80` cites `EffectDispatcher.swift:201-234` and the new `EventLogLineTests` case.

The previous review marked no criterion not met.

## Findings

1. **nit**, `Sources/KokoCore/Events/Effect.swift:10`. The rewrap for the previous finding 3 left the last comment line at 110 columns, where its neighbours are at most 80. Fix: move "the Engine shows an announcement at once wherever it sits." onto a line of its own.

No regressions: the fix touches only log calls, doc comments and docs. No test was weakened or deleted (the diff adds one test case and removes none). No scope creep.

## Other checks

- **Typecheck:** `swift build --build-tests && scripts/lint.sh` under the bounded runner (540 s): exit 0.
- **Test files cited from records (1):** `Tests/KokoPlatformTests/EventLogLineTests.swift` passed at this tree (relay record: `scripts/test-file.sh Tests/KokoPlatformTests/EventLogLineTests.swift`).
- **Test files run (1):** `scripts/test-file.sh Tests/KokoPlatformTests/EngineEveryDisplayTests.swift` (the dispatcher's code, which the fix changed): exit 0, 19 tests.
- **Runner stops:** none (no exit 124).
- **Not run:** the full suite and e2e, which the ship driver runs. Manual check 24 is owner-only.

VERDICT: APPROVED

Re-review, round 2. I checked the fixes in `git diff f8174c99..HEAD` (commit 240ad3d5) against review.md. The source code is unchanged. The fix adds two tests, a one-sentence doc change, and a comment in the Issue file.

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | minor | resolved | EventChangeLinesTests.swift:636-643 adds `a resumed launch writes a re-matched window left alone or back while koko was stopped`. It persists `savedDesk()` and sets window 7's `isLeftAlone` in the after state, then the reverse. It expects exactly `["12 window 7 left alone"]` and `["12 window 7 back"]` after the launch line (`dropFirst()`). The whole list is compared, so the test would also catch a stray `joined` or `ws` line for the re-matched window. The Issue's comments now record the reading (issue line 94), and the spec text already said "a re-matched one only when it changed workspace or was left alone or back". |
| 2 | minor | resolved | EngineDispatchTests.swift:892-914 adds `a relaunch in another boot after a crash turns each saved window into a waiting place`. It persists a launched engine's state with boot 99 and `cleanShutdown = false`, relaunches it through `launchedEngine(loggingTo:persisted:)` (the core's own `relaunch`), and reads the lines back from a temp-folder `EventLogFile`. It compares the full list of `launch`/`window` lines: `launch resumed boot other previous run crashed displays 1 -> 1 windows rematched 0 places 2 forgotten 0`, windows 3 and 4 `joined`, and windows 1 and 2 `gone -> place N ws 1 waiting`. A change in how `relaunch` leaves places would change the counts or the `gone ->` lines and fail this test. |
| 3 | nit | resolved | docs/spec/persistence-and-recovery.md:251 now says "the saved display count and the state's after the launch, the connected displays unless the launch's observation was ignored (locked or no displays), when it stays the saved count". That matches `after.displays.count` (EventChangeLines.swift:123). |

## Acceptance criteria re-checked

- [met] **The counts add up:** rematched + places + forgotten equals the number of windows in the persisted state. — The new Engine test goes through the real `relaunch` and gets `rematched 0 places 2 forgotten 0` for 2 saved windows. The pure tests from round 1 still cover the other sums. No source change since round 1.
- [met] **The fates:** — The re-matched-window reading is now pinned by EventChangeLinesTests (no `joined`; `left alone`/`back` only when the flag changed) and recorded in the Issue's comments. `gone -> place … waiting` and `joined` are now also covered through the core's own relaunch in EngineDispatchTests. The other fates are still covered by the round-1 pure tests.
- [met] **Tests, written first and seen failing:** — Both added tests are in files whose relay records pass at this HEAD. Neither test removes or weakens an earlier assertion: the diff only adds lines to the test files.

## Findings

No open or new findings.

## Checks run

- Typecheck: I ran `swift build --build-tests && scripts/lint.sh` under `relay timeout 540`. It exited 0.
- passed at this tree, relay record: `scripts/test-file.sh Tests/KokoPlatformTests/EventChangeLinesTests.swift`
- passed at this tree, relay record: `scripts/test-file.sh Tests/KokoPlatformTests/EngineDispatchTests.swift`
- Totals: 2 test files cited from records, 0 test files run. The fixes touch only these two test files, plus docs and the Issue file.
- No command reached its bound (no exit 124). I did not run the full suite: the ship driver runs it.
- Scope: no source change. The doc change is the one sentence from finding 3. I found no scope creep.
- Not checked: a relaunch on two displays and a live reboot. Both are owner-only, as the Issue states.

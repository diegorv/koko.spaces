VERDICT: APPROVED

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | minor | resolved | `EffectDispatcher.swift:109` now applies the re-park skip rules and the cap only when `wereParked.contains(window)`. `Engine.swift:162-166` builds `wereParked` from `before.windows`, the state before the event. The only caller of `dispatchReparks` is `Engine.process`. A comeback switch parks windows that were shown before the event, so those parks now go through `enqueue` the way `dispatch` queues them. Escaped windows were already parked before the event, so their re-parks still face the pending-move, landing and cap rules. The new test `EngineDispatchTests.swift:291` reproduces round 1's probe. I checked that it fails without the fix: I removed `, wereParked.contains(window)` for a moment, and expectations `:315` (last call is `park`) and `:316` (21 moved) failed. Then I restored the file with `git checkout`, and the test passes on HEAD. The doc comments at `EffectDispatcher.swift:95-98` and `Engine.swift:147-150` match the code. |
| 2 | minor | rejection stands | Round 1 allowed either a code fix or a recorded limitation. The Resolution records it as a known limitation for the Issue's comments at delivery, and no code changed for it. Deliver still has to write it into the Issue's comments. |
| 3 | minor | resolved | `RandomSequenceTests.swift:250-251` lists `.launched, .switchTo, .switchToNumber, .sendFrontWindow, .newWorkspace, .cancelNewWorkspace, .setBuildMode, .toggleBuildMode, .chooseTemplate, .rename, .pointer, .quit` and has no `default:`. `swift build --build-tests` passes, so the switch is exhaustive (SW-40). |
| 4 | nit | resolved | Record-only. The Resolution files it as a Story 55 exception for the Issue's comments at delivery. |
| 5 | nit | resolved | `discovery.md` now names `LeftAloneComebackTests.swift` in "Files" and in Plan step 2. |

## Acceptance criteria re-checked

- [met] An Engine test: after a switch, the activation caused by koko's own focus effect produces no further switch. — `EngineDispatchTests.swift` passes on HEAD (exit 0), including the no-switch-loop test. The `dispatchReparks` change does not touch the non-observed `dispatch` path that this test uses.
- [met] The random-sequence generator includes activations of shown, parked and untracked windows in both views, and left-alone windows coming back, and the invariants hold. — `scripts/test-file.sh Tests/KokoCoreTests/RandomSequenceTests.swift` exits 0. The only change there is the exhaustive case list, and the outcome counters are unchanged.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exits 0 and `scripts/lint.sh` exits 0, both run by me. The targeted test files pass (listed below). The full `swift test` run is deliver's job.

## Findings

No open or new findings.

- Regressions: none found. The behavior change is narrow. Before the fix, every park in an observed batch went through the skip rules and counted against the cap. Now only parks of windows that were already parked do. A newly matched window of a non-active workspace, which is parked for the first time in an observation, is no longer counted toward its cap on that first park. If it escapes, later observations count it, because by then it is parked. That fits the dispatcher's definition of a re-park.
- No test was weakened or deleted. The diff adds one test and replaces a `default:` with explicit cases.
- Scope: only `EffectDispatcher.swift`, `Engine.swift` and the two test files changed outside `.scratch/`, and each change traces to findings 1 and 3.

## Checks run (by me, each exit status read on its own)

- `swift build --build-tests`: exit 0. `scripts/lint.sh`: exit 0.
- `scripts/test-file.sh`, all exit 0: `Tests/KokoPlatformTests/EngineDispatchTests.swift`, `Tests/KokoCoreTests/RandomSequenceTests.swift`, `Tests/KokoPlatformTests/EngineObservingTests.swift`, `Tests/KokoPlatformTests/EngineEffectsTests.swift`, `Tests/KokoPlatformTests/EngineTests.swift`.
- Probe for finding 1: I removed the `wereParked` guard for a moment, and `EngineDispatchTests` exited 1 with the new test failing at `:315` and `:316`. The file was restored with `git checkout`, and the worktree is clean apart from this review file.
- Full suite not run: deliver runs it.
- Not verified: the dispatcher fix was not tried live, only through the fake window system.

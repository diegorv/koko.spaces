VERDICT: APPROVED

## Previous findings

| # | Finding (review.md) | Status | Evidence |
|---|---|---|---|
| 1 | nit: no test covers a move still pending behind another effect in its lane | resolved | Commit 0a18a85 adds `a scan that reads a window while its restore waits behind another in its app's lane keeps the restore's frame` (EngineDispatchTests.swift:271-299). Terminal 11 and Terminal 12 share pid 501 (:19-20), so they share a lane. The test asserts that only Terminal 11's restore has reached the window system before the scan (:291), so Terminal 12's restore is in `lane.pending`. I ran the mutation myself: with `[lane.current] + lane.pending` reduced to `[lane.current]` in EffectDispatcher.swift:129, `scripts/test-file.sh Tests/KokoPlatformTests/EngineDispatchTests.swift` exited 1, and only the new test failed, at :295 (`recordedFrame(of: terminal12, in: engine) == leftHalf`). I then restored the source (`git status` clean). |
| 2 | nit: `windowsBeingMoved(observedAt:)` duplicates the re-park guard | rejection stands | In `dispatchReparks` (EffectDispatcher.swift:111-123), `enqueue(effect)` runs inside the same loop that checks `lanes[binding.pid]?.hasMove(of:)`. A set built once before the loop would miss a move an earlier effect of the same batch enqueued. Rebuilding it for each park would scan every lane each time. The reason holds, and the finding was optional. |

## Acceptance criteria re-checked

- [met] With the fix they pass; every existing test passes unchanged. — At HEAD, `scripts/test-file.sh Tests/KokoPlatformTests/EngineDispatchTests.swift` exited 0 (15 tests), `scripts/test-file.sh Tests/KokoCoreTests/ObservedTests.swift` exited 0 (31 tests), and `swift test --filter '^KokoPlatformTests\.Engine'` exited 0 (71 tests in 10 suites). `git diff main...HEAD --numstat -- Tests` shows only added lines (41/0 and 85/0), so no existing test changed.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exited 0 and `scripts/lint.sh` exited 0, both run by me at HEAD. The targeted tests above pass. The full suite is deliver's to run.

## Findings

None open or new.

## Other checks

- The fix round changed only Tests/KokoPlatformTests/EngineDispatchTests.swift (+30 lines) and the workflow's own review.md (Resolution section). No source change, no test weakened or deleted, no scope creep.
- The worktree was clean before and after the mutation check.
- Not verified: behaviour on a real Mac. The fakes are the only evidence.

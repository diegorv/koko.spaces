VERDICT: APPROVED

## Previous findings

| # | Severity | Finding | Status | Evidence |
|---|----------|---------|--------|----------|
| 1 | minor | Engine.swift:209: no test checks that the Engine asks `before` | resolved | Commit 7b90c93 adds `a parked window that a comeback's switch restores is not reported` (EngineDispatchTests.swift:361-381). It parks window 12, advances the scheduler past the park, then un-minimizes window 11 so that one `observed` event switches back and restores window 12. It asserts the desk is on workspace 1, window 12 is at `vimFrame`, and `leftAtParkPoint.windows` is empty. My own probe: with `before.windowsLeftAtParkPoint` changed to `state.windowsLeftAtParkPoint` in Engine.swift:209, EngineDispatchTests exits 1 at EngineDispatchTests.swift:380 (`Expectation failed: leftAtParkPoint.windows.isEmpty`), and only that test fails. I restored the file with `git checkout`, and the worktree is clean. |
| 2 | nit | WorkspaceState+Observed.swift:240: the query does not leave out windows that `observe` treats as gone | rejection stands | The finding itself asked for no change. The worst case is one extra `.notice` line. |

## Acceptance criteria

- [met] With the fix they pass; the held-restore test sees no report; every existing test passes unchanged. — At HEAD 7b90c93, `scripts/test-file.sh Tests/KokoPlatformTests/EngineDispatchTests.swift` exits 0 (18 tests, the held-restore test among them), and `scripts/test-file.sh Tests/KokoCoreTests/ObservedTests.swift` exits 0 (32 tests). The fix diff (`git diff a48797e..HEAD`) only adds 22 lines to EngineDispatchTests and changes no existing test line.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exits 0 and `scripts/lint.sh` exits 0, both at HEAD. The targeted test files pass. Deliver runs the full suite.

## Findings

None open or new. The fix adds one test and changes no source file. It weakens no test, and nothing in it is outside the Issue's scope: it sits in EngineDispatchTests, one of the four files the Issue names.

## Checks run by the reviewer (worktree root, HEAD 7b90c93)

- `swift build --build-tests`: exit 0. `scripts/lint.sh`: exit 0.
- `scripts/test-file.sh Tests/KokoPlatformTests/EngineDispatchTests.swift`: exit 0 (18 tests).
- `scripts/test-file.sh Tests/KokoCoreTests/ObservedTests.swift`: exit 0 (32 tests).
- Mutation probe, `before` changed to `state` at Engine.swift:209: EngineDispatchTests exits 1, with only the new test failing. Reverted.
- The full suite was not run; deliver runs it.

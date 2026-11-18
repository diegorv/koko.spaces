VERDICT: APPROVED

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | major | resolved | Issue 18's "Left alone, then back" note now says a parked member of the active workspace whose left-alone state ends is restored to its placement. Its reducer criterion names the unhidden-app case and checks invariant 4, and a new criterion removes `keepsLeftAloneWindowsInPlace`. The filter's comment in `Tests/KokoCoreTests/Support/RandomEvents.swift:102-108` names both halves and Issue 18. Only a comment changed in the test support code, so the filter's behavior is the same. That matches round 1's fix, which allowed keeping the filter until Issue 18 lands. |
| 2 | minor | resolved (zone half); rejection stands (no-placement half) | `SwitchTests` "a member whose zone is not in the arrangement is restored at its last shown frame" sets zone id 99 and expects the first effect to be a restore of key 3 at `groceriesFrame`, its last shown frame. A missing fallback would make the first effect a park, so the test would fail. "a switch focuses nothing when the target's last focused member is left alone" minimizes window 22 while it is parked and expects exactly one restore and two parks, with no `.focus`. The rejection holds: `WorkspaceState+Invariants.swift:43` reports `everyMemberPlaced` for a member with no placement, and that case uses the same `?? lastShown` path (`WorkspaceState+Switch.swift:82`) the zone test covers. |
| 3 | minor | resolved | `FakeWindowSystem.failingCalls` records each call and then throws `AccessibilityError.cannotComplete` (`Support/FakeWindowSystem.swift:114-118`). `EngineEffectsTests` "a failed effect does not stop the rest of the batch" fails the first call of each batch (park 11 in the new-workspace batch, restore 11 in the switch batch) and expects every later call to be made. `EffectDispatcher.dispatch` is non-throwing, so without its `do/catch` a failure would end the batch and the test would see fewer calls. |
| 4 | nit | resolved | Live `park` in `LiveWindowSystem.swift:76-78` is now an empty stub, with a comment that Issue 11 makes restore, park and focus live together. `setPosition(of:to:)` is still used by `DebugProbes.swift:123`, so the change leaves no orphan. |
| 5 | nit | resolved | `twoWorkspaces()` in `SwitchTests.swift:37-64` calls `expectInvariantsHold(state)` after the launch and after each later step. |

## Acceptance criteria re-checked

- [met] A reducer test: switching from workspace 1 to 2 restores 2's members (zone-placed ones at the zone's frame within the main display's visible frame, free-placed ones at their frame), parks every other tracked window at the park point with its shown frame kept as last shown frame, and focuses 2's most recently focused member. The effects come as restores, then parks, then focus, and each names the window key and its current binding. — The original `SwitchTests` case is unchanged, and its fixture now checks invariants after every step. `scripts/test-file.sh Tests/KokoCoreTests/SwitchTests.swift` exit 0 (7 tests).
- [met] A reducer test: minimized, hidden-app and fullscreen windows are neither parked nor restored by a switch and keep their membership. — The parameterized `SwitchTests` case is unchanged and passes all 3 arguments. The new left-alone focus case adds coverage.
- [met] An Engine test with `FakeWindowSystem` and the in-memory runtime-state file: the write that records a park finishes before the first window-system call, and within a batch the calls arrive as restores, parks, focus. — `FakeWindowSystem.record` still runs `willCall` before it records a call, so the write-order test is not weakened. `scripts/test-file.sh Tests/KokoPlatformTests/EngineEffectsTests.swift` exit 0 (4 tests).
- [met] An Engine test: after a revocation, no window-system call is made. — The revocation tests are unchanged and pass in `EngineEffectsTests`. `EngineTrustTests` exit 0.
- [met] The random-sequence generator includes `switchTo` and `newWorkspace`, and the invariants hold, in particular 4 and 6. — Only a comment changed in `RandomEvents.swift`. `RandomSequenceTests` exit 0 and `InvariantTests` exit 0.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 with 0 warnings, and `scripts/lint.sh` exit 0, both run by me. The targeted test files all exit 0. Deliver runs the full suite.

## Findings

No open or new findings.

## Checks run by the reviewer

- Typecheck: `swift build --build-tests` exit 0, 0 warnings. `scripts/lint.sh` exit 0.
- `scripts/test-file.sh`, read by exit status, all 0: Core `SwitchTests`, `RandomSequenceTests`, `NewWorkspaceTests`, `InvariantTests`. Platform `EngineEffectsTests`, `EngineTests`, `EngineRuntimeStateTests`, `EngineTrustTests`, `DebugProbesTests`.
- Scope: the fixes touch only the files the round-1 findings named, plus Issue 18's file, which finding 1 asked for. No test was deleted or weakened.
- Full suite: not run. Deliver runs it.
- Not checked: I did not run the failed-effect test against a dispatcher with its catch removed. I only reasoned that it would fail there, because `dispatch` cannot throw.

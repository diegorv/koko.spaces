# 25: Quit cancels a pending title write

**What to build:** a quit cut short by a hung app leaves a runtime state that still records the parked windows, as ADR-0005 and the Engine's quit branch intend. Today a title-only change observed less than `titleWriteDelay` before the quit leaves a title write scheduled. That timer can fire while the quit waits for its restores, and it writes the state the quit already produced (`cleanShutdown` true, parked windows marked shown) before those restores have landed. If a hung app then makes the termination timeout end koko, the file says every window is on screen while some are still parked.

**Files:** Sources/KokoPlatform/Engine/Engine.swift, Sources/KokoPlatform/Engine/Engine+RuntimeState.swift, Tests/KokoPlatformTests/EngineDispatchTests.swift

**Blocked by:** none

**Status:** resolved

**Notes:**

- Found by the MVP 01b architecture analysis on 2026-11-18, by reading the code only; not reproduced yet.
- The path: the quit rule sets `cleanShutdown` and marks parked windows shown before any restore runs (WorkspaceState+Relaunch.swift:122-126, WorkspaceState+ShowAll.swift:18-26). The Engine dispatches the restores, waits for them, then persists (Engine.swift:155-157 for the contract, :165-170 for the branch). The title-write timer is not cancelled during that wait (Engine+RuntimeState.swift:39-42), and `startWrite()` snapshots the current state when it fires (:60-74). `titleWriteDelay` and `terminationTimeout` are both 3 s (Engine+RuntimeState.swift:8, Engine+Termination.swift:6).
- **Test first**, in EngineDispatchTests next to the hung-app logout test: launch; send an observation that changes only a title; advance 1 s; make an app hang; quit; advance past `titleWriteDelay` and then past the termination timeout. Expect the written state to have `cleanShutdown == false` and the hung app's windows still recorded as parked. Run it and see it fail before any fix.
- **Fix**: in the quit branch, cancel the pending title write before dispatching the restores. The quit's own write after the restores already includes every title. If the test passes without a fix, record that under Comments, change no source, and close the Issue as not a bug.

**Rules:** SW-11, SW-15, SW-22; ADR-0005.

- [x] A failing Engine test reproduces the early write (or the Comments record that it passes on today's code, and no source changes).
- [x] With the fix, the test passes, and the existing quit, logout and title-debounce tests pass unchanged.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-18, branch `issue/25-quit-cancels-a-pending-title-write`: the quit branch of the Engine now cancels a pending title write before dispatching its restores, so the debounced write can no longer land the quit's state early. New EngineDispatchTests case reproduces it (red before the fix); review round 1 fix made the test's fixture match required. Tests: `swift build --build-tests`, `scripts/lint.sh`, EngineDispatchTests exit 0; full suite (`swift test`) on b26bef7 exit 0 (136 tests in 27 suites and 284 tests in 34 suites). Reviews: round 1 APPROVED (one minor finding, fixed), round 2 APPROVED (no findings).

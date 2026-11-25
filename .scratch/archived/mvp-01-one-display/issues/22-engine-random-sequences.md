# 22: Random sequences for the Engine

**What to build:** a seeded random-sequence test for the Engine, the shell's counterpart of the core's `RandomSequenceTests`. The core's random sequences prove the reducer keeps its invariants under any mix of events, but the Engine's own coordination (the scan in flight, the activation after a scan, the window-id check, the runtime-state writes, the title-write debounce, trust edges and services) is only covered by hand-written scenarios. This test mixes those inputs at random over a fake clock, so an interleaving nobody wrote a test for still runs. It changes no behaviour: it is test code, plus the smallest test seam a missing hook needs.

**Files:** Tests/KokoPlatformTests/

**Blocked by:** 12, 18, 20, 21

**Status:** resolved

**Notes:**

- **Why last:** every MVP 01 Issue before it adds Engine coordination; the generator covers the finished set of inputs, and runs after all of them.
- **Harness:** the Engine built as in the existing Engine tests, from `FakeWindowSystem`, `FakeRuntimeStateFile`, `FakeTrustSource`, `FakeScheduler`, `FakeDisplayProvider`, `FakeNativeTilingDetector` and the fake services; no new fakes unless an input below has none.
- **Generator:** a seeded generator (SW-47: a `SplitMix64` in `Tests/KokoPlatformTests/Support/`, since the one in `Tests/KokoCoreTests/Support/` belongs to another test target) picks each step from the Engine's real inputs: trust readings (grant, revocation, the same reading again), observation triggers (window, app, display and timer signals), app activations, menu choices (`switchTo`, `newWorkspace`), pointer events through the mouse tap, a hung or failing window-system call, a title-only change, the clock advancing by a random amount, and, rarely, quit as the last step. Inputs go in through the Engine's public entry points and the fakes, never by calling its private helpers.
- **Checks after each step, once the scheduler and the event loop have drained:**
  - the core's invariants hold on `engine.state` (the core's `invariantViolations()` is empty);
  - no window-system call happened while untrusted, and none after a revocation until the next grant;
  - for every event that returned effects, the runtime state was written before the first of those effects reached the window system (ADR-0005);
  - once drained, the last runtime state written equals `engine.state`;
  - no scan, launch, write or window-id check task is left running once drained.
- **Determinism:** the same seed gives the same window-system call log and the same final state.
- Prior art: `Tests/KokoCoreTests/RandomSequenceTests.swift` (its seeds, its guard test that the generator really exercises every input) and the Engine tests in `Tests/KokoPlatformTests/`.
- A finding the test exposes is fixed in this Issue only when the fix is small and local; otherwise it is recorded under Comments with the seed that reproduces it, and the failing case is kept as a known-issue test marked with `withKnownIssue`.

**Rules:** SW-15, SW-22, SW-23, SW-47; ADR-0005.

- [x] An Engine random-sequence test runs at least 1,000 random steps for each of three seeds, and after every step all five checks in the notes hold.
- [x] A determinism test: running the same seed twice gives the same window-system call log and the same final state.
- [x] A guard test: for each seed, the generated sequence includes at least one grant, one revocation, one observation trigger, one activation, one menu switch, one pointer drag, one hung or failing call, one title-only change and one clock advance past the title-write debounce.
- [x] No production code changes, apart from test seams the test needs; each seam is named in the Issue's Comments.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-18, branch `issue/22-engine-random-sequences`: `EngineRandomSequenceTests` with `Support/RandomEngineRun.swift` (1,000 steps per seed, seeds 1, 42 and 20 261 117, every run ending with quit; even seeds launch trusted).
  - Test seams in production code: `Engine.queuedEventCount` (events sent and not yet handled, so a test sees the private loop go idle) and `Engine.didHandle` (each event with the effects the core returned, before the runtime-state write, for the ADR-0005 check). Test-side changes: `FakeDisplayProvider` is a class so displays can change mid-run; `FakeWindowSystem.releaseOldestCall()`.
  - Findings, each fixed small and local with a hand-written regression test (`EngineObservingTests`, `EngineTests`); every one is a window-system read after a revocation:
    - a scan requested in the same main-actor turn as a revocation still observed (seed 1, step 383, at the generator of commit `f777a8a`); the scan's task now checks cancellation before it reads;
    - a window-id check tick in the same turn as a revocation still read the window ids (seed 1, step 5, commit `08d5678`); same fix;
    - a check replaced by the next tick was never cancelled (SW-11), so a revocation missed it (seed 104, step 13); each tick now cancels the check it replaces;
    - a launch whose grant was revoked before its task ran still observed (seed 126, step 13); it now stops after reading the runtime state, and the next grant launches.
  - Defaults: "hung call" is a held call (`holdsCalls`), held across steps and released one at a time (released together, the lanes resume in an order that varies between runs); real hangs wait real seconds. The written state may lag the Engine's in titles only, for less than `titleWriteDelay`, as ADR-0005 writes title-only changes debounced. No finding is left as a known issue.
- 2026-11-18, branch `issue/22-engine-random-sequences`, deliver: review round 1 APPROVED, fixes from it at `a460624` (stricter random-run checks); review round 2 APPROVED (one optional nit on call-key FIFO entries in `RandomEngineRun.swift`, left as is). Typecheck (`swift build --build-tests`, `scripts/lint.sh`) exit 0; `EngineRandomSequenceTests` exit 0; full suite `swift test` at `a460624` exit 0, 0 failures.

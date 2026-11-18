# Issue 22 discovery

Test code over the Engine harness of the existing Engine tests; the generator follows `Tests/KokoCoreTests/RandomSequenceTests.swift` (seeds 1, 42, 20 261 117, guard test).

## Files
- `Sources/KokoPlatform/Engine/Engine.swift:112-114` (`send`), `:133-138` (`run`), `:151-153` (`process`): two test seams, see below. No behaviour change.
- `Tests/KokoPlatformTests/Support/SplitMix64.swift` (new, copy of the core tests' one, SW-47).
- `Tests/KokoPlatformTests/Support/FakeDisplayProvider.swift`: a struct with fixed displays; becomes a `@MainActor final class` so a display signal can change the displays. Every caller builds it the same way.
- `Tests/KokoPlatformTests/Support/RandomEngineRun.swift` (new): the Engine built from the fakes, a pointer service on a `FakeMouseTap`, a `FakeService` standing in for the observation triggers (a trigger is delivered only while it is started), the random world (apps, windows, displays), the step generator and the five checks.
- `Tests/KokoPlatformTests/EngineRandomSequenceTests.swift` (new): the three tests (checks, determinism, guard).

## Seams (to be named in the Issue's Comments)
1. `Engine.queuedEventCount`: events sent and not yet handled. "The event loop has drained" is not observable otherwise: the loop and its stream are private, and `finish()` ends it for good.
2. `Engine.didHandle`: told of each event and its effects after the reducer, before the write. The ADR-0005 check needs each event's effects; nothing else exposes them.

## Plan
1. Seams, then `SplitMix64`, `FakeDisplayProvider` → class; run the Engine test files.
2. `RandomEngineRun`: each step is one input through the fakes or the Engine's package entry points (trust reports, `requestScan`, `send(.activated)`, `choose`, `mouseTap.send`, `scheduler.advance`, held/failing calls, `quit`); then drain (pointer, launch, scan, window-id check, writes, the loop via `queuedEventCount`, effects unless calls are held) until a round changes nothing; then the checks.
3. Checks: invariants; a window-system call (restore/park/focus via `willCall`, observations, window-id reads, position writes by count) only while trusted; at each call the last written state is that of an event whose effects hold the call, or a later one (quit's restores excepted: they precede the write by design); after the drain the written state equals `engine.state` apart from transient fields, with titles allowed to lag less than `titleWriteDelay`; the drain reaches a quiet round.
4. Tests: 1,000 steps × 3 seeds; same seed twice → same `calls` and final state; guard counts.

## Defaults taken
- "Hung call": the fake's held calls (`holdsCalls`) held across steps until a release step; real `hungPIDs` waits real seconds (scan timeout 3 s, hang 10 s), too slow for 1,000 steps. "Failing call": the next restore/park/focus fails, or an app stops answering.
- Scan in flight: a compound step holds observations, triggers a scan, runs one other input, then releases.
- Menu choices only while the menu enables them (`canSwitch`); triggers and pointer events only while services run, as in the app.
- "Equals engine.state": compared on the persisted part (drag, eligibility, focus history, name prompt, pending re-assert are transient).

## Risks
- Determinism across runs depends on main-actor job order around the concurrent JSON encode and scan reads; the determinism test is what proves it.
- Runtime: 12 runs of 1,000 steps; kept under a few seconds each or trimmed.

## Found while building
- Four window-system reads after a revocation, each fixed in `Engine+Observing.swift` / `Engine+Launch.swift` with a regression test; listed with seeds in the Issue's Comments. A step of two inputs with no drain between them (half the time the second is a trust reading) is what exposed them.
- Held calls released together resume in a varying order; released one at a time, the call log is deterministic (checked over 40 extra seeds). Every run now ends with quit, so the quit path runs for each seed.

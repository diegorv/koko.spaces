VERDICT: APPROVED

## Previous findings

| # | Severity | Status | Evidence |
|---|---|---|---|
| 1 | blocker | resolved | `EffectDispatcher.enqueue` (`Sources/KokoPlatform/Engine/EffectDispatcher.swift:124-137`): a restore or park of K now removes every pending effect whose `window == K`, the focus included, and a focus removes the pending focus (`movedWindow == nil`) from every lane. A focus does not drop its own window's restore, so `restore K, focus K` in one batch still works. I traced both new tests against the old code. In the 1, 2, 1, 2 test, the old `removeAll { $0.movedWindow == window }` left `focus 11` pending behind Terminal's park. In "a newer focus in one app drops the pending focus of another app", Terminal 11 is minimised, so no park of 11 is queued, and only the cross-lane line removes `focus 11`. Both tests would fail on the old code and both pass now. The doc comment and spec.md:325 describe the new rule. A focus already in flight can still land late. The fix report says so, and the spec only promises to cancel pending effects. |
| 2 | major | resolved | `EffectDispatcher.init` and `Engine.init` take `reparkCapped: (@MainActor (WindowKey) -> Void)?`, and the default is the old `os.Logger` notice. The cap test (`Tests/KokoPlatformTests/EngineDispatchTests.swift:176-213`) asserts nothing is reported after 3 escapes, exactly `[terminal11Key]` on the 4th, and still one report after the minute has passed. Production callers pass nothing, so they keep the log line. |
| 3 | minor | resolved | spec.md:301 says "Within each app…" and notes that one app's focus can land before another's park. spec.md:325 adds the cross-app focus rule, and spec.md:363 says "within each app, restores run before parks, which run before focus". All three match the code. |
| 4 | minor | resolved | The crash test (`Tests/KokoCoreTests/RelaunchTests.swift:207-243`) adds Chat window 32 (key 4), already shown at `randomFrame`, with a `#require` on its binding. It keeps the exact effect-list assertion and checks that key 4 stays `.shown(frame: randomFrame)`. |
| 5 | nit | rejection stands | Each test builds its own `FakeWindowSystem`, Engine and `FakeScheduler`, so a leftover hung sleep only touches its own test's fake when it wakes. The hung-app tests passed here in their usual time. Making the sleeps cancellable would add complexity, and the fix step's reason for not doing it holds. |

## Acceptance criteria

- [met] An Engine test: switches 1, 2, 1, 2 sent back to back end with the fake window table matching workspace 2's desk, and for each window key only its latest pending move runs. — `EngineDispatchTests` "switches 1, 2, 1, 2 back to back end on workspace 2's desk, only each window's latest pending move runs, and the last focus is workspace 2's" now has a focused member in both workspaces. It asserts the frames and the exact calls per app (Terminal `park 11, park 11, park 12`; Notes `park 21, restore 21, focus 21`). Passes.
- [met] Reducer tests: a parked window observed back on screen produces exactly one park effect; the same observation with the left mouse button down produces none. An Engine test with an injected clock: after 3 re-parks of one window within a minute, the next one is not dispatched and is logged. — The reducer half is unchanged (`ObservedTests`). The Engine cap test now sees the report through the injected `reparkCapped` sink: exactly window 11's key on the 4th escape, which the default sink logs. Passes.
- [met] Reducer tests: `launched` from a non-clean persisted state of the same boot restores only out-of-place active members and parks only out-of-place others. — `RelaunchTests` crash test now includes an active member already in place (key 4), which gets no effect. The effect list is exactly `restore 3`, `park 2`. Passes.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 with 0 warnings, and `scripts/lint.sh` exit 0. The targeted test files all exit 0 (listed below). The full suite is deliver's to run.

## Findings

1. **nit**, `Tests/KokoPlatformTests/EngineDispatchTests.swift:144`: in "a newer focus in one app drops the pending focus of another app", `guard case .answered(var windows) = windowSystem.apps[0].answer else { return }` makes the test pass without checking anything if the fixture's answer ever stops being `.answered`. Fix: replace the `return` with `Issue.record(...)` before returning, or use a `#require`-style check, so a changed fixture fails the test.

## Checks I ran

- Typecheck: `swift build --build-tests` exit 0, no `warning:` lines in the log. `scripts/lint.sh` exit 0.
- `scripts/test-file.sh`, each exit status read directly (all 0):
  - `KokoPlatformTests`: EngineDispatchTests (8), EngineEffectsTests (4), EngineMenuTests (2), EngineTests (5), EngineObservingTests (6), EngineRuntimeStateTests (9), EngineTrustTests (6), DebugProbesTests (10), SingleInstanceTests (2).
  - `KokoCoreTests`: RelaunchTests (15), RandomSequenceTests (3).
- Fix diff `5142956..HEAD`: it touches only `EffectDispatcher.swift`, `Engine.swift`, two test files, spec.md and the review record. No test was weakened or deleted: both renamed tests keep their old assertions and add new ones. There is no scope creep.
- Not checked: the full suite (deliver's job). I did not re-run a mutation of the cross-lane line. I traced that by reading the code.

## Resolution

1. nit, fixed: the `guard case .answered` in "a newer focus in one app drops the pending focus of another app" now calls `Issue.record` before returning, so a changed fixture fails the test. No finding rejected.

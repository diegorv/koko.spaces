# Issue 08 discovery

Builds on `work/07` (`TrackedWindow.parkedTopLeft`, `isAtParkPoint`, `FakeWindowSystem.parkLandsAbove`). What differs: the park point is also recorded when a park lands, read back from the window, not only from a settled observation.

## Files that change

- `Sources/KokoPlatform/WindowSystem/WindowSystem.swift:33`: `park` returns the top-left the window reports once moved (`CGPoint?`, nil when it cannot be read).
- `Sources/KokoPlatform/WindowSystem/LiveWindowSystem.swift:78`, `Accessibility/AccessibilityWorker+Windows.swift:21`, `AccessibilityElement.swift:45`: the park plan, then a read of `kAXPositionAttribute` on the same window, in one call on the app's thread.
- `Sources/KokoPlatform/Engine/EffectDispatcher.swift:178`: keeps each landed park's read-back top-left until the Engine takes them.
- `Sources/KokoPlatform/Engine/Engine.swift:186` (`process`): before the event, hands the landings to the core as `parkLanded` events, so the next event (an observation included) sees them; the runtime-state write covers them.
- `Sources/KokoCore/Events/Event.swift`, `Workspace/WorkspaceState+Handle.swift`: `case parkLanded(window: WindowKey, topLeft: CGPoint)` sets `parkedTopLeft`; no effects.
- `Tests/KokoPlatformTests/Support/FakeWindowSystem.swift:53`: `parkLandsAbove` defaults to 40; `park` returns where it put the window.
- Exact-frame asserts y 981 -> 941 in `EngineDispatchTests`, `EngineEffectsTests`, `EngineMenuTests` (frames of parked windows in the fake table; requested park points in `calls` stay 981).
- `Tests/KokoCoreTests/ObservedTests.swift`: a row in `ParkPointRow` and `LeftAtParkPointRow` where the park landed at 941 with no observation in between.
- `Tests/KokoCoreTests/RandomSequenceTests.swift:139`: the exhaustive `Event` switch gets the new case.
- Docs: `GLOSSARY.md:122` and `.scratch/mvp-01-one-display/spec.md:264` say the park point is also the read-back position.

## Plan

1. Discovery; commit.
2. Default `parkLandsAbove` to 40, fix the frame asserts; run Engine test files, see "a window whose restore failed is reported at the next scan, once" fail; commit.
3. Core: event case + test rows (red), handle it (green); commit.
4. Platform: `park` returns the read-back, dispatcher keeps landings, Engine folds them in; e2e test green; commit.
5. Docs; targeted checks.

## Why not a stream event

`send(.parkLanded)` from the dispatcher would queue behind events already sent and is never consumed by tests that drive `engine.process` directly. Folding the landings in at the start of `process` keeps the single serial loop (SW-7), is deterministic, and still records the point before any later observation is decided.

## Risks

- The live read-back right after the AX set is not verified on a real Mac (SW-24); if macOS clamps the window later, the read is the requested point and nothing changes from today.
- A landing recorded after the switch back (window already shown) is intended: a failed restore leaves it there; a restore that lands is seen on the main display and clears it.
- Each landing changes the persisted state, so the next event writes at once (as Issue 07's observed recording does).

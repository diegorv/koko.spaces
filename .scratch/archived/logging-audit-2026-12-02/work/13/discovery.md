# 13 discovery: a window koko does not manage says why, and a changed CoreGraphics id

No `spec.md` in the feature folder; the Issue and `README.md` hold the decisions. Lines at 7581987e. The id-change line repeats `work/28` (pure `EventChangeLinesTests` on built states, literal e2e fixtures copied from the Swift tests).

## Files that change

- `Sources/KokoCore/Eligibility/Eligibility.swift`:
  - new `Decision` (`managed`, `minimized`, `settling`, `unmanaged(UnmanagedReason)`) and `UnmanagedReason: String` (`settled`, `role`, `subrole`, `layer`, `small`, `not settable`, `window id 0`, `not regular`, `koko`).
  - new non-mutating `decision(for:of:at:)` reading `managed`, `firstSeen` and the time; `isManaged` (`:30-43`) switches over it and only records (insert into `managed`, keep `firstSeen`).
  - `passesRule` (`:55-62`) becomes `refusal(_:of:) -> UnmanagedReason?`, first failing check in this order: koko, not regular, role, subrole, window id 0, layer, small, not settable.
- `Sources/KokoPlatform/Engine/EventLogLine.swift`: `unmanaged(index:pid:windowID:reason:)` text, and a pure `newlyUnmanaged(in:state:reported:)` that picks the answered, listed, untracked candidates whose decision is `.unmanaged` and not yet in `reported`, and returns the reported ids kept (those still listed).
- `Sources/KokoPlatform/Engine/Engine.swift`: `reportedUnmanaged: Set<UInt32>`; after `logChanges` (`:529`), for an `.observed` event, write each pick at notice with the bundle id private.
- `Sources/KokoPlatform/Engine/EventChangeLines.swift` `windowLines` kept-window loop (`:256-264`): `window <k> cg <old> -> <new>` when `binding.windowID` differs.
- Tests: `Tests/KokoCoreTests/EligibilityTests.swift` (a decision row per reason, `settled`, minimized, settling, managed); `Tests/KokoPlatformTests/EventLogLineTests.swift` (line text and `newlyUnmanaged`); `Tests/KokoPlatformTests/EngineDispatchTests.swift` (FakeWindowSystem + temp `EventLogFile`, copy of `each event with effects ... activation names its window` `:740`); `Tests/KokoPlatformTests/EventChangeLinesTests.swift` (id change).
- `e2e/src/fixtures/events.ts`: `unmanaged` into `tested`, `cgChanged` into `changed`; `e2e/src/oracles/events.test.ts` parses them as `other`.
- `docs/spec/persistence-and-recovery.md:250-251`: the two lines.

## Plan (tests first, each seen failing)

1. Eligibility decision tests; then `decision`/`refusal`, `isManaged` through it; `EligibilityTests` green.
2. Line and pick tests; `EventLogLine` functions; Engine wiring test; Engine bookkeeping.
3. Id-change test; `windowLines`; e2e fixtures, oracle test, spec; targeted checks.

## Defaults taken

- The Engine asks after `state.handle`: `isManaged` has recorded `firstSeen`, so the query returns what the core decided. A window the state tracks is skipped (after a relaunch eligibility starts fresh, so a tracked window need not be in `managed`).
- Pruning reads the observation's window list on every `observed` event, the one the pick reads. A locked observation with an empty list would prune and later re-write a line: rare, visible, recoverable.
- When several checks fail, the first in the order above is named (koko before `not regular`, since koko is an accessory app).
- A resumed launch also writes an id change for a re-matched window whose id differs (its window lines read the saved state).

## Risks

- An Engine test that counts change lines on a native-tab swap could see the new line; run `EngineDispatchTests` and the tab-swap tests.

# 23 discovery: the effects line, the level rule, the activation line

No `spec.md` in the feature folder; the Issue and `README.md` hold the decisions. Lines at 79f713de (Issue 22 merged). The Issue's references hold, shifted by Issue 22: `processed` and its log call are now `Engine.swift:427-437`; `EventLogLine.level(for:)` is `EventLogLine.swift:57-73`. Same test pattern as `work/22` (temp-folder `EventLogFile`, `EngineDispatchTests.launchedEngine(loggingTo:)` at `:68-87`).

## Files that change

- `Sources/KokoPlatform/Engine/EventLogLine.swift`:
  - `level(for:shownChanged:displaysChanged:hadEffects:)`: `.default` when `hadEffects`; the parameter is required, so every caller says it.
  - `effects(of index: Int, _ effects: [Effect]) -> String`: `effects of <n>: restore 12 park 41,42 focus 12 activateKoko movePointer announce`.
  - `activation(_ index: Int, pid: Int32, focusedWindow: UInt32?, tracked: WindowKey?) -> String`: `activation <n> pid <p> window <k|untracked cg <id>|none>`.
- `Sources/KokoPlatform/Engine/Engine.swift:427-437` (`process`): pass `hadEffects: !effects.isEmpty`; then, at `.default`, the effects line when there are effects, and for `.activated` the activation line, the tracked window looked up in `before` (the state the event is handled against), its `fingerprint.app` as the private part.
- `Tests/KokoPlatformTests/EventLogLineTests.swift`: existing `level(for:)` calls gain `hadEffects: false` (strings untouched); new tests.
- `Tests/KokoPlatformTests/EngineDispatchTests.swift`: one wiring test through `launchedEngine(loggingTo:)`.
- `e2e/src/fixtures/events.ts`, `e2e/src/oracles/events.test.ts`: literal fixtures copied from the new Swift tests, parsed as `other`.
- `docs/spec/persistence-and-recovery.md:242-256`: the level rule, the two lines, evidence (the spec would be wrong otherwise).

## Plan (tests first, each seen failing)

1. `EventLogLineTests`: effects text (kind order, empty kinds left out, `+<k>` past 20), level table with and without effects for `activated`, `parkLanded`, `pointer`, `launched`, `observed`, activation text for the three window cases. Then `EventLogLine`.
2. `EngineDispatchTests`: a switch that parks Terminal's windows writes `#n ...` then `effects of <n>: park ...`; an activation of a tracked window writes `activation <n> pid 501 window <k>` with private `com.apple.Terminal`; an event with no effects writes no `effects of`. Then `Engine.process`.
3. e2e fixtures and oracle test; spec text.

## Defaults taken (open questions)

- Order in the file: `processed`, then `effects of`, then `activation`.
- Cap: the first 20 keys, then `+<k>` as one more comma item: `park 1,...,20,+3`.
- `activateKoko`, `movePointer` and `announce` are named once however many there are; keys keep the batch's order.
- Private part (D1): the tracked window's bundle id (`fingerprint.app`); none for `untracked` and `none`, since the state holds no bundle id for a pid it does not track.
- An activation dropped as read before koko's park (`isReadBeforeKokoParked`) still writes its activation line.

## Risks

- Volume: about 1-4k activation lines a day (Issue estimate), within the 100 MB cap.
- `E2E: quick` is not run by this step.

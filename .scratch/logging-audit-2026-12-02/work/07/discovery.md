# 07 discovery: the dropped-effects line

No `spec.md` in the feature folder; the Issue and `README.md` hold the decisions (D4: a new line, no oracle prefix). Lines at 9349edf0 (Issue 03 merged). Same pattern as `work/23` (pure line in `EventLogLine`, wiring test through a temp-folder `EventLogFile`, literal e2e fixture); only the differences are listed.

## Files that change

- `Sources/KokoPlatform/Engine/EffectDispatcher.swift:45`: `private var isRunning` becomes `private(set) var isRunning`, so the Engine can read it. The guards at `:103` and `:121` stay: the dispatcher still drops the batch.
- `Sources/KokoPlatform/Engine/EventLogLine.swift:92-119`: `effectsDropped(of index: Int, count: Int) -> String`, `effects of <n> dropped: dispatcher stopped (<k>)`.
- `Sources/KokoPlatform/Engine/Engine.swift`, `process`: one private helper writes the line, at notice, when the effects are not empty and the dispatcher is not running; called just before the three hand-offs: the quit branch (`:530`), `dispatchReparks` (`:556`), `dispatch` (`:569`). Each comes after the `effects of <n>:` line (`:461`).
- `Tests/KokoPlatformTests/EventLogLineTests.swift:470-505`: the line's text.
- `Tests/KokoPlatformTests/EngineDispatchTests.swift:68-87`: `launchedEngine(loggingTo:)` gains `trusted: Bool = true` (`FakeTrustSource(initial:)`); one wiring test.
- `e2e/src/fixtures/events.ts`, `e2e/src/oracles/events.test.ts:97-101`: a literal fixture copied from the Swift test, parsed as `other`.
- `docs/spec/persistence-and-recovery.md:247`: one bullet for the line, and its tests in the evidence.

## Plan (tests first, each seen failing)

1. `EventLogLineTests`: `effectsDropped(of: 412, count: 4) == "effects of 412 dropped: dispatcher stopped (4)"`. Then `EventLogLine`.
2. `EngineDispatchTests`: an Engine with Accessibility never granted, launched by sending `.launched` (as `launchedEngine` does; the untrusted Engine never launches itself), handles `.newWorkspace` (parks Terminal's windows), an observation that sees window 11 where it was (the park never ran, so the core re-parks it) and `.quit` (restores): each writes the dropped line right after its `effects of <n>:` line's position, same `<n>`, `<k>` = its `effects` count, at notice; the launch (no effects) writes none. The same `.newWorkspace` on a trusted Engine writes none. Then `Engine.process` and the dispatcher's `isRunning`.
3. e2e fixture and oracle test; spec bullet.

## Defaults taken

- The line goes where the hand-off is, so other lines of the event (activation, change lines, the quit's arrangement line) can come between `effects of <n>:` and it. The criterion asks only "after".
- The observation's line is written before `dispatchReparks`, whose own drops (`dropped park of window`) do not happen while stopped.

## Risks

- Volume: one line per effectful event while untrusted; zero while trusted.
- No e2e scenario reaches the line (the e2e runs are trusted); only the oracle parse is tested.

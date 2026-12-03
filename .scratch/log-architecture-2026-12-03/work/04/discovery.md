# 04 discovery: the step's log lines leave the body of `Engine.process`

Lines at 80cca3ff. Issue 29 is merged there; in `Engine.swift` it touched only `watchTrustAndTiling` (`:289-295`), outside `process`. Issues 11 and 18 and the three sibling tickets (the quit's duplicate arrangement line, `DragLines.drop` from the core, `Transitions` reasons from the core) land first and touch this path, so re-check every line number below and every log statement in `process` before starting, and move what they added along with the rest. This is a pure move: no line's text, private part, order, level or category changes, and no existing test changes.

## Files that change

- New `Sources/KokoPlatform/Engine/StepLog.swift`: an internal `@MainActor struct StepLog` that holds `eventLog`, the `leftAtParkPoint` report with its default (`Engine.swift:176-178, :249-253`), the five dedupe states (`:185-195, :213-216`) and the helpers (`:591-656`). It has one method per point of the step, and each method takes its inputs as arguments:
  - `handled(_:index:queued:before:after:effects:)`: the processed, effects and activation lines (`:472-493`), with `displaysChanged` and `shownChanged`.
  - `changed(by:index:from:to:drop:)`: the drag, change, transition and unmanaged lines, then the invariants (`:537-538`). `drop:` is 02's report from `handle`'s inout overload (nil when `isReadBeforeKokoParked` skips `handle`). If Issue 11 wrote its lines here, it also takes `effects:`.
  - `dispatching(_:index:dispatcherRunning:)`: the dropped line (`:543, :570, :584`).
  - `reparked(_:before:after:hadEffects:) -> Bool`: the park-point reports, then `isLaunched && shouldRead`, then `eventHadEffects` (`:573-581`).
  - `stacked(_:in:kokoPID:index:)` (`:617-619`) and `dispatched(_:)` (`:586`).
- `Sources/KokoPlatform/Engine/Engine.swift`:
  - `process` (`:451-589`) calls each point where the code it replaces sits now, and `init` builds the `StepLog`.
  - The five properties, `leftAtParkPoint` and the four helpers are removed.
  - The log sentences of the doc on `process` (`:416-417`, `:433-444`) name the points; their detail moves to `StepLog`'s docs.
  - The window-server read stays in `process` (`let entries = await windowSystem.onScreenWindowList()` before `stacked`).
- `Tests/KokoPlatformTests/EngineDispatchTests.swift`: two pinning tests are added under `// MARK: Step order`. No existing test is edited.

## Plan (tests first, each seen failing)

1. At the base, list every log statement of `process` and its helpers in order, and compare the list with `work/04/notes.md`. Add what Issues 11, 18 and the sibling tickets put there.
2. Pinning test A, stopped dispatcher (`launchedEngine(loggingTo:settings:pid:trusted:persisted:)`, `:73-89`), one or two engines: a relaunch into a repeated number (`:855`), `newWorkspace`, an observation that re-parks (`:814`), `reorderWorkspace` with an app rule (`:986`), Issue 11's switch and front-window cases, `quit`, and a scan in which a shown window of the shown workspace is seen at its park point (moved there with `windowSystem.move`) while the scan's effects are dropped (`dispatching` then `reparked` in one step).
3. Pinning test B, running dispatcher: the failed-restore scan of `:1398` (park-point line, then stacking), the activations (`:770-772`), a drag (`:1093`), a scan in which Terminal does not answer (transitions), then a quiet scan, a changed `onScreenWindowListOverride` and a scan with effects (`eventHadEffects` after `shouldRead`), then an event whose write is held (`FakeRuntimeStateFile.holdsWrites`) while trust is revoked (`FakeTrustSource.report(false)`; `launchedEngine` builds its trust source inline at `:80`, so the test needs its own handle), then released.
4. Each compares the full ordered list of `(category, level, text, privatePart)` for categories `events`, `observing` and `termination` with a literal list. Seen passing at the base, seen failing on each deliberate swap (invariants before changes, park point after stacking, `eventHadEffects` before `shouldRead`, the dispatcher read before `persist`), swap reverted, committed as `test:` before any Sources change.
5. `StepLog` and the rewiring in one `refactor:` commit. Then the typecheck, and `scripts/test-file.sh` on `EngineDispatchTests`, `EngineTrustTests`, `EngineRequestTests`, `EngineRandomSequenceTests`, `EngineQuitSavesArrangementTests`, `EventLogLineTests`, `EventChangeLinesTests`, `DragLinesTests`, `StackingLinesTests`.

## Defaults taken (open questions)

- `StepLog` is a struct (SW-36), stored as `@ObservationIgnored private var stepLog`. It is `@MainActor` because it calls the park-point closure. It does no I/O, so the loop's wait on the window list (C7) stays visible in `process`.
- The parameters of `Engine.init` stay the same, so no test setup changes.
- 01 removes `logArrangementSavedAtQuit`; keeping `termination` in the pinned categories checks that `process` writes none.
- `StepLog` gets no unit tests of its own: nothing behaves differently, and moving the wiring tests to it (C5) is another ticket.

## Risks

- `persist` and `writeSettings` write from tasks, in categories the pinning tests leave out. The dispatcher writes some `events` lines synchronously inside the step: `dispatchReparks` writes `dropped park of window …` (`EffectDispatcher.swift:136, :140`), and `dispatch` writes `movePointer…` (`:238, :242`). They stay in `EffectDispatcher`, appear in the pinned lists, and fix `reparked` after `dispatchReparks` and `dispatching` before both dispatch calls.
- `docs/spec/parking-and-rescue.md:131` cites `Engine.swift:216`, which moves to `StepLog.swift`; like the ADR-0005 link, it is not fixed here.

- The dropped check reads `isRunning` right before each dispatch, after `await persist`: a trust revocation during the write stops the dispatcher.
- `eventHadEffects` must stay after `shouldRead`. If `dispatching` takes it over, an observation reads the list because of its own effects.
- `handled` must get the state right after `handle`, before the renumber re-handle (`:529-536`). `changed` comes after that re-handle and before `didHandle` and the quit branch.
- `.debug` processed lines never reach the day file, so a reviewer checks their arguments by reading the code.
- ADR-0005's link `Engine.swift#L478-L512` is already stale; it is not fixed here.

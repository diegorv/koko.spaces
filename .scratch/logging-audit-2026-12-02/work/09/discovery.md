# 09 discovery: the invariant check in production

No `spec.md` in the feature folder; the Issue and `README.md` hold the decisions (D4: a new line, no oracle prefix; D7: after every event but `pointer`, `.fault` once per violation, no timing test). Lines at 6824f0fd (Issue 07 merged). Same pattern as `work/07` (pure line in `EventLogLine`, wiring test through a temp-folder `EventLogFile` in `EngineDispatchTests`, literal e2e fixture, one spec bullet); only the differences are listed.

## Files that change

- `Sources/KokoCore/Workspace/InvariantViolation.swift:2`: `Hashable`, so the open violations are a set keyed by invariant and detail.
- `Sources/KokoCore/Workspace/WorkspaceState+Invariants.swift:145, 149, 159, 166, 191`: the details name a variant by its index (`variant 1`), never its name; the seat detail drops the bundle id (`seats an app twice`).
- `Sources/KokoCore/RuntimeState/VariantMirror.swift:14-17`: `owners` built by a loop of plain assignments (last workspace with a number wins), as `variantDefinitions` (`WorkspaceState+VariantDefinitions.swift:10-23`).
- `Sources/KokoPlatform/Engine/EventLogLine.swift` (after `effectsDropped`, `:96`): `invariantBroken(_:index:event:)`, `invariant broken <invariant> at #<n> <kind>: <detail>` (uses the private `kind`), and the pure step `newlyBroken(_:open:) -> (written, open)`.
- `Sources/KokoPlatform/Engine/Engine.swift`: a field `openViolations` next to `stacking` (`:188`); in `process`, right after `logChanges` (`:525`) and before `didHandle` and both `persist` calls (`:533`, `:536`), for every event but `pointer`: run the check, write each newly broken one at `.fault`.
- Tests: `Tests/KokoPlatformTests/EventLogLineTests.swift` (line text; the step: new written, open not, cleared-and-back written again); `Tests/KokoCoreTests/VariantMirrorTests.swift` (new: two workspaces with number 1 do not trap, the last owns it, the check says `numbersUniqueAndInRange`); `Tests/KokoCoreTests/InvariantTests.swift` (no detail holds a variant name or a bundle id); `Tests/KokoPlatformTests/EngineDispatchTests.swift:68-87` (`launchedEngine(loggingTo:)` gains `persisted:`; one wiring test).
- `e2e/src/fixtures/events.ts`, `e2e/src/oracles/events.test.ts`: literal fixture copied from the Swift test, parsed as `other`.
- `docs/spec/persistence-and-recovery.md` (Event log list, after the dropped-effects bullet, and its evidence): one bullet.

## Plan (tests first, each seen failing)

1. `VariantMirrorTests` (traps today), then `VariantMirror.init`.
2. `InvariantTests`: names and bundle id out of the details, then the details.
3. `EventLogLineTests`: line and step, then `EventLogLine`.
4. `EngineDispatchTests`: relaunch from a launched state plus a second workspace with the same number; one `.fault` line `invariant broken numbersUniqueAndInRange at #<n> launched: …`, after the `#<n> launched` line when that one is in the file; an `observed` after it writes none. Then `Engine`.
5. e2e fixture and oracle test; spec bullet.

## Defaults taken

- Duplicates inside one check (two identical violations) write one line.
- A bad variant name says why: `is blank`, `is not trimmed` or `repeats`, so the detail still tells the cases apart without the name.
- The check sits after the renumber re-handle and the change lines, so a quit's line comes before its restores and its write.

## Risks

- Cost: one pass over the state per event, not measured (no timing test, per D7).
- No e2e scenario breaks an invariant; only the oracle parse is tested. Multi-display: same check on any number of displays, not read on two.

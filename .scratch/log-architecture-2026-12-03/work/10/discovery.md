# 10 discovery: the processed line drops its ` not connected` marker

The first version of this file planned a core query (`namesGoneDisplay`). The owner chose on 2026-12-03 to drop the marker and build no query; that plan is removed here and is in this file's git history (commit 929c6d4f). "What the code does today", "Reachability" and "Consumers" are re-checked against main at d9f0476d; line numbers moved where Issues 02 and 03 added code.

No `spec.md` in this folder; the Issue, the README's D1 and its ledger row are the decisions.

## What the code does today

- `EventLogLine.processed` (`Sources/KokoPlatform/Engine/EventLogLine.swift:45-57`) appends ` not connected` at `:50` when `namedDisplay(event)` (`:306-314`, `switchTo`/`switchToNumber` with a display and `focusDisplay`, `default: nil`) is not in `connected`. Doc at `:38-44`.
- `Engine.process` passes `connected: before.displays.map(\.id)` (`Sources/KokoPlatform/Engine/Engine.swift:480-483`; it was `:475-478`).
- The core refuses a gone display on its own: `connected(_:)` (`WorkspaceState+Handle.swift:269`), `displayActedOn(naming:)` (`:280-282`), the `focusDisplay` and `createWorkspace` arms (`:127`, `:131`), `switchRoute(of:)` (`WorkspaceState+SwitchCheck.swift:85-91`). None of it changes.
- `ActionLines.switchLine` (`ActionLines.swift:19`) writes `<n> switch refused: display gone` from `switchTarget(of:)` (`SwitchCheck.swift:49`).

## Reachability (unchanged)

Only a `koko://switch?...&display=<key>` URL reaches a gone display (`AppDelegate.swift:46`); the CLI resolver and the menu refuse or never send one. So the focus line without a reason is unreachable by a user.

## Consumers of the marker (unchanged)

`EventLogLineTests.swift:144-164`; `e2e/src/fixtures/events.ts:43-52` (`switchToNumberGone`, `switchToGone`, `focusDisplayGone`); `e2e/src/oracles/events.test.ts:80-81`; `docs/spec/bar-bridge.md:105` and its Evidence `:107`. No scenario, driver or probe.

## Files that change

- `Tests/KokoPlatformTests/EngineDispatchTests.swift`: new test after `each switch writes one switch line ...` (`:1220-1245`), using `launchedEngine(loggingTo:)` (`:73`), `records(in:)` (`:92`) and `numbered(_:after:in:)` (`:1204`). One fake display (`laptop`), gone key `DisplayID(uuid: "GONE", index: 0)` as in `EventLogLineTests.swift:145`. Direct `process` calls give `queued 0`.
- `EventLogLine.swift`: drop `connected:` (`:47`), line `:50`, `namedDisplay` (`:306-314`), the marker sentences of the doc (`:41-43`).
- `Engine.swift:482`: drop `connected:`.
- `EventLogLineTests.swift`: delete the test at `:144-164`, remove `connected: both` from the 22 other calls, and the now-unused `both` (`:11`).
- `e2e/src/fixtures/events.ts:43-52`, `e2e/src/oracles/events.test.ts:80-81`: delete.
- `docs/spec/bar-bridge.md:105`, `:107`; `docs/spec/persistence-and-recovery.md:269` (the `EngineDispatchTests` switch clause gains the new test).

## Plan

1. Engine test first; run it, see the two processed-line checks fail (marker present) and the `switch refused` check pass. Commit `test:`.
2. Builder, Engine call and `EventLogLineTests` in one commit (they compile together). Run both test files.
3. e2e fixtures and oracle test; `bun test` and `bun run typecheck` in `e2e`.
4. Spec text. Then the targeted checks (typecheck with lint, both test files).

## Defaults and risks

- The new test's name: `a switch or a focus naming a display that is not connected writes no marker, and the switch says display gone`.
- Issue 04 of this folder and `change-cost-refactor` 03/04 touch `EventLogLine.swift` and `EventLogLineTests.swift`; whichever lands later rebases on this.
- Not checked: a real unplugged display or `koko log` on a Mac (the Issue says so).

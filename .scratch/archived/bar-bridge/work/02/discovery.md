# Issue 02 discovery: the bar snapshot is a projection of the state

## Files that change

- `Sources/KokoCore/BarSnapshot/BarSnapshot.swift` (new): `package struct BarSnapshot: Codable, Equatable, Sendable` with nested `Workspace` and `App`, and `init(state:pid:appName:)`.
- `Tests/KokoCoreTests/BarSnapshotTests.swift` (new): the five tests the Issue names.
- Nothing else. The Engine writing it is Issue 03.

## Plan

1. Write `BarSnapshotTests` against the planned API; run `scripts/test-file.sh`, see it fail to compile.
2. Add `BarSnapshot`:
   - `protocolVersion = 1`, `pid: Int32`, `ready = state.desk.active != nil`, `active: Int?` (the id raw value).
   - `workspaces` maps `state.workspaces` in the state's order (no re-sort: the reducer keeps it by number, then creation; `WorkspaceState+Switch.swift:46-49`).
   - `apps`: `Set` of `member.app` over members with `window != nil`, sorted by raw value, each `App(bundleId:, appName: appName(id) ?? id.rawValue)`.
   - Field types are plain `Int`/`String`, so the JSON reads exactly the Contract (`"active": 4`, not a nested id).
3. Add `static let encoder` (or `encoded()`) using `[.prettyPrinted, .sortedKeys]` (SW-32), so Issue 03 and the test share it.

## Prior art

- `Sources/KokoCore/StatusMenu/StatusMenuModel.swift`: a pure projection with an `init(state:...)`.
- `Tests/KokoCoreTests/StatusMenuModelTests.swift`: builds extra workspaces by appending to `Fixtures.launchedState()`; `Fixtures.launchedState(apps:)` makes windows members of Workspace 1.

## Defaults taken

- Unnumbered `number` encodes as `null`, not absent: it matches the Contract's example literally, so "the encoded keys are exactly the Contract's" holds for every workspace. Needs a hand-written `encode(to:)` on `Workspace` (synthesized code omits nil); decoding stays synthesized and accepts both. Pinned by the stored-JSON test.
- `active` is `null` before the first `launched` event (same rule as `number`), so the key set never varies.
- `pid` is `Int32` (`pid_t`), passed in.
- `ready: false` and no workspaces for `WorkspaceState()`: falls out of the state, no special case.

## Risks

- `prettyPrinted` whitespace is Foundation's; the stored-string test pins it. If a Foundation update changes it, the test fails loudly, which is what we want for the Contract.
- `.sortedKeys` orders `apps` entry keys as `appName`, `bundleId`; the bar parses JSON, so order is cosmetic.

# 02: The bar snapshot is a projection of the state

**What to build:** a pure `BarSnapshot` in KokoCore, built from `WorkspaceState` like `StatusMenuModel` (Sources/KokoCore/StatusMenu/StatusMenuModel.swift), with the exact shape of the spec's Contract: `protocolVersion` 1, `pid`, `ready`, `active` and `workspaces` (`id`, `number`, `name`, `apps` of `bundleId` and `appName`). It is `Codable` and `Equatable`, so the Engine can compare two of them and encode one. `pid` and an `appName` lookup (`(BundleID) -> String?`) are passed in, so the core reads nothing from the environment.

**Files:** Sources/KokoCore/BarSnapshot/BarSnapshot.swift, Tests/KokoCoreTests/BarSnapshotTests.swift

**Blocked by:** none

**Status:** resolved

**Notes:**

- `ready` is `desk.active != nil` (Sources/KokoCore/Workspace/Desk.swift:3-4).
- `workspaces` keeps the state's order (by number, then creation; WorkspaceState.swift).
- `apps`: one entry per distinct bundle id among the workspace's members that have a window (`Member.window != nil`), in a stable order (by bundle id), so an unchanged desk always encodes the same bytes. An app whose name the lookup cannot give uses its bundle id as `appName`.
- An unnumbered workspace encodes `number` as null or leaves it out; the bar accepts both. Pick one and pin it in a test.
- Encode with `.sortedKeys` (SW-32).
- **Test first** (SW-23, SW-20):
  - the Contract's example: workspace id 4 with number 2 named "Workspace 3" stays three separate values, and `active` is the id;
  - the state before the first `launched` event gives `ready: false` and no workspaces;
  - two windows of one app in a workspace give one app entry;
  - a missing name falls back to the bundle id;
  - the encoded JSON of a small state equals a stored string with the Contract's keys, so a renamed field fails the test.

  Run them and see them fail before the type exists.

**Rules:** SW-14, SW-20, SW-23, SW-29, SW-32, SW-43.

- [x] The tests fail first, then pass.
- [x] The encoded keys are exactly the Contract's.

## Comments

- 2026-11-19, branch `issue/02-desk-snapshot-projection`: added `BarSnapshot`, the bar's projection of the desk state, with tests pinning the Contract's keys. A fix round (105be5a) added a test that a not-ready snapshot encodes `"active": null`; the `window != nil` filter test is deferred to MVP 02. Tests: full suite at 105be5a exit 0 (147 tests in 28 suites and 298 tests in 37 suites, no failures). Reviews: round 1 APPROVED, round 2 APPROVED.

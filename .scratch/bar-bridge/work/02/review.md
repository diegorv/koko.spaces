VERDICT: APPROVED

## Acceptance criteria

- [met] The tests fail first, then pass. — The red commit d28fc30 adds only `Tests/KokoCoreTests/BarSnapshotTests.swift` (`git show --stat d28fc30`: 1 file, no source), so at that commit `BarSnapshot` does not exist and the file cannot compile. The green commit 3a80cf1 adds the type and changes the tests in two setup lines only: `desk.active` set by `switchTo` instead of by hand, and no invariant check on `WorkspaceState()`, since invariant 1 reports "no active workspace" before the first launch (WorkspaceState+Invariants.swift:12-16). Assertions are unchanged. I ran `scripts/test-file.sh Tests/KokoCoreTests/BarSnapshotTests.swift` on HEAD: exit 0, 5 of 5 tests pass. The full suite is deliver's to run.
- [met] The encoded keys are exactly the Contract's. — The stored-string test (`a small state encodes to the Contract's JSON…`, BarSnapshotTests.swift:96-139) compares the whole `encoded()` output with a literal holding exactly `active`, `pid`, `protocolVersion`, `ready`, `workspaces`, and per workspace `apps`, `id`, `name`, `number`, and per app `appName`, `bundleId`. That is the spec's Contract key set. It pins `"number" : null` for an unnumbered workspace, the Issue's "pick one and pin it". `encoded()` uses `[.prettyPrinted, .sortedKeys]` (BarSnapshot.swift:90-94, SW-32).

## Findings

1. minor, Sources/KokoCore/BarSnapshot/BarSnapshot.swift:80. The top-level hand-written `encode(to:)` exists only to write `"active": null` while not ready, and no test pins it. The one encoding test has `active == 1`, and the pre-launch test checks only the Swift value (`snapshot.active == nil`, BarSnapshotTests.swift:55). If someone deletes this `encode(to:)`, the synthesized encoder omits `active` for a not-ready snapshot and all five tests stay green. The impact is low: the bar ignores a snapshot whose `ready` is false. But the discovery and the build report both list this as a deliberate decision ("the key set never varies"). Fix: in `the state before the first launched event…`, also assert that the encoded JSON has `"active" : null` (for example, decode `encoded()` with `JSONSerialization` and check that the `active` key is present and `NSNull`). Otherwise, drop the override and say the key is left out.
2. nit, Sources/KokoCore/BarSnapshot/BarSnapshot.swift:70. The `window != nil` filter, a rule the Issue names ("members that have a window"), is not tested. Removing it leaves every test green, because in MVP 01 a windowless member breaks invariant 2, so no valid fixture has one. Fix: none needed now. Add a test when MVP 02 brings members whose app is not running (the spec's open question).

## Other checks

- Typecheck: `swift build --build-tests` exit 0; `scripts/lint.sh` exit 0 (it also enforces the SW-14 import fence).
- Tests my verdict rests on: `scripts/test-file.sh Tests/KokoCoreTests/BarSnapshotTests.swift`, exit 0, 5 of 5. The branch changes no existing code, so no other test file covers the diff. The full suite was not run (deliver runs it).
- Issue notes and spec decisions, checked against the code:
  - `ready` is `desk.active != nil` (BarSnapshot.swift:67).
  - `active` is the id's raw value, not the number (BarSnapshot.swift:68). The Contract-example test switches to id 4, which has number 2, and expects `active == 4`.
  - `workspaces` keeps the state's order with no re-sort. The reducer inserts new workspaces by number, then creation (WorkspaceState+Switch.swift:46-49).
  - `apps` is distinct and sorted by bundle id. A missing name falls back to the bundle id (BarSnapshot.swift:70-74).
  - `pid` and the name lookup are passed in. The code reads no environment, and the only import is Foundation (SW-14, SW-43).
  - The type is `Codable`, `Equatable` and `Sendable`. A decode round-trip is asserted.
- Rules:
  - SW-20: test names are raw-identifier sentences.
  - SW-29: every non-private type has a `///` doc comment.
  - SW-23: the invariants are checked on every post-launch state.
- Issue 03 as revised on main (ef268eb) needs the snapshot to be encoded off the main actor and compared with the last one written. `BarSnapshot` is `Sendable` and `Equatable`, and `encoded()` is nonisolated, so it supports both.
- Scope: the diff touches only the Issue's two files plus `work/02/discovery.md`. No scope creep.
- Worktree clean before the review file was added.

## Resolution

1. Fixed. The pre-launch test now decodes `encoded()` with `JSONSerialization` and expects the `active` key to be `NSNull`. With the top-level `encode(to:)` removed, that test fails (`json["active"] is NSNull → false`); with it restored, 5 of 5 pass.
2. Accepted as a nit with no change now, as the review says: MVP 01 invariant 2 forbids windowless members, so no valid fixture has one. A test comes with MVP 02's members whose app is not running.

# Issue 01 discovery: an app that quits leaves a waiting place

Pre-written against 4c3bf683 before the run; re-check every file:line in the Issue's worktree. First Issue of the feature: nothing here builds on an earlier one. Every symbol 02, 04, 06 and 07 extend (the record, the clock field, the capture primitive, the gone-window branch, the settle step) is created here.

## Files that change

- `Sources/KokoCore/Workspace/WaitingPlace.swift` (new): `WaitingPlace` (Codable, Equatable, Sendable: `MemberID`, `BundleID`, owner `WorkspaceID`, pid, process start, `Frame`, `DisplayID`, `title: String?`, `isProvisional`); `PlaceClock`, a struct whose one stored property in 01 is `validUntil: [MemberID: Duration]` (end of validity); the 10 min constant. 02 adds `closedAt: [MemberID: Duration]` and 06 adds `filled: [WindowKey: …]` as new properties of the struct. `Frame`, `DisplayID`, `MemberID` come from `TrackedWindow`/`Member` (`TrackedWindow.swift:5-40`, `Member.swift:3`).
- `Sources/KokoCore/Workspace/WorkspaceState+WaitingPlaces.swift` (new): capture primitive (copies `forgetWindow`'s body, `Membership.swift:115-125`, but calls `workspaces[owner].remember(member.id)` with no exception, `Workspace.swift:70-78`, then `forgetPlacements(of:)` in every other workspace); `isProcessGone(pid:start:in:)` over `observation.apps` using `processStartTolerance` (`Relaunch.swift:6`); gone-window branch; settle (expiry); `dropPlace(_:)` (record, clock entry, `forgetPlacements(of:)` in every workspace).
- `WorkspaceState.swift`: stored `waitingPlaces: [WaitingPlace] = []` and `placeClock = PlaceClock()` next to `savedArrangements` (:20); `CodingKeys` (:190-193) gains `waitingPlaces`; decode after `savedArrangements` (:207-209) through a wrapper whose `init(from:)` does `try? WaitingPlace(from:)`; encode always writes it; transient list comment :184-188.
- `RuntimeStateChange.swift:23-33`: `persistedPart` sets `state.placeClock = PlaceClock()`. Doc :12-15.
- `WorkspaceState+Observed.swift`: gone loop :284-286 (`forgetWindow(key)` becomes the gone-window branch; `decision.gone` already has swapped keys removed, :211,:217); settle called in `apply` before it (:284); docs :7, :247. The `isLocked`/no-display guard is `observe` :42, so both new steps inherit it. Gone windows are computed at :140-145: gone when the window id is unlisted, the pid is not in `runningPIDs`, or the app reported it destroyed.
- `WorkspaceState+Relaunch.swift`: clock hook between `namePrompt = nil` (:58) and `observe` (:82), replacing the whole clock with `observation.time + 10 min` per place; doc :8-41. The `forgetWindow` drop at :75-78 stays.
- `WorkspaceState+Membership.swift:110-114` doc. `Arrangement.swift:13-16` and `Invariant.swift:32-35` docs. `Invariant.swift`: new case after `seatsInTheLayout` (:40), name `waitingPlacesWellFormed`; check in `WorkspaceState+Invariants.swift` as `// 13` after `// 12` (:158-174). Third rule: collect ids of members and places, then walk `workspace.variants[*].arrangements[*].remembered` keys (as `// 11` walks, :135-156).
- `WorkspaceState+Delete.swift:76` (`workspaces.remove(at: index)`) and `WorkspaceState+Switch.swift:198`: before removing, drop every place whose owner is that workspace.
- Docs: `docs/spec/windows-come-and-go.md` :4 (the "no 'remember the app' today" sentence: quit half only, 04 does the reopen), heading :97 (body :99-103; its Evidence line lists `ObservedTests` names and `ClosedAppPolicy.swift`), :165 (it says "Eight invariants", already stale at 12; keep the edit to the membership sentence), :171, :189 (Fixed values table, add 10 min), :209; `docs/spec/persistence-and-recovery.md:11`; `docs/spec/workspaces.md` :53 (cancel at the prompt) and :129 (delete): the workspace's places go with it. Pins: `e2e/scenarios/day/day-02-...scenario.ts:399`, `e2e/src/scenarios-test/scenario-list.test.ts:240`, both naming the old heading "An app that quits: every window is forgotten".
- Tests: new `Tests/KokoCoreTests/WaitingPlaceTests.swift`; edits in `Tests/KokoCoreTests/InvariantTests.swift`, `RuntimeStateCodecTests.swift`, `RandomSequenceTests.swift`, `Support/RandomEvents.swift`, `VariantTests.swift`, and in `Tests/KokoPlatformTests/`: `EngineRuntimeStateTests.swift`, `Support/RandomEngineRun.swift`. All sit under the Issue's `Tests/KokoCoreTests/` and `Tests/KokoPlatformTests/` folders.

## Plan

1. Tests first, one commit per file, all failing: `WaitingPlaceTests` (capture, process identity, no-place cases, expiry boundaries 9:59 / 10:00, relaunch clock, workspace delete, cancelled prompt), `InvariantTests` (invariant 13 and the rewritten :337 test: make member 7 a member of a second workspace), `RuntimeStateCodecTests`, `EngineRuntimeStateTests`. Stubs for `WaitingPlace` and the field so they compile.
2. Record, field, codec, `persistedPart`. Codec and `runtimeStateChange` tests green. Commit.
3. Capture primitive, gone-window branch, settle, relaunch hook, drops in delete and cancel. `WaitingPlaceTests` green. Commit.
4. Invariant 13. Fix `VariantTests`, `RandomEngineRun.persisted` (:836: also zero the clock), random tallies. Run the whole `KokoCoreTests` and `EngineRandom*` for every seed. Commit.
5. Doc comments, spec edits, e2e pins; `cd e2e && bun test && bun run typecheck`. Commit.
6. Checks (`.agent-relay-lite/config.json`): `swift build --build-tests && scripts/lint.sh`, then `swift test`.

## Prior-art tests

- `ObservedTests.swift`: `terminal`/`notes` apps (:10-16, pids 501/502, process start = pid x 10, `Fixtures.swift:64-71`), `twoTerminalWindows` (:19), `placements`/`memberWindows` (:29,:33); quit with CoreGraphics still listing: :148; gone while the process runs: :165, :175. A pid with a new start needs `ObservedApp(... processStart:)` directly (`RelaunchTests.swift:11` takes `processStart:`).
- `Fixtures.observation(apps:alsoListed:isSessionLocked:time:)` (`Fixtures.swift:89-102`) already carries `time`; locked case is its `isSessionLocked`. Apps absent from `apps` are absent from `runningPIDs` too.
- `RelaunchTests.swift:23-47` (`persisted()`, `relaunch(...)`) for the launch clock; `DeleteTests.swift:38` (`threeWorkspaces`), :231; `NewWorkspaceTests.swift:238` (window joins the new workspace, then cancel) for the cancel case.
- `InvariantTests.swift:337` and `stateWithOneWindow`; `RuntimeStateCodecTests.swift:253` (missing field), :159 and :175 (transient field, `.none`), :362 (remembered round-trip), :505-554 (`savedArrangements` key stripped from JSON).
- `EngineRuntimeStateTests.swift:248-270` (Terminal quit, `file.writtenState()`), `FakeWindowSystem` apps list.
- `RandomSequenceTests.swift`: counters :85-151, `before`/`state` per step :159-164, tallies like `cancels` :258-259, `#expect(... > 0, "seed")` block :438-464.

## Risks

- Expiry in the random sequences is not reached as the Issue's note says. `RandomEvents.swift:207-210` relaunches on about 4% of steps (every ~25 steps, ~40 s of simulated time) and each relaunch resets every clock to 10 min ahead. Expiry then needs ~400 steps with no relaunch. Add an occasional time jump of at least 10 min drawn from `escapes` (`RandomEvents.swift:979` area; the stream is declared at `:67`), so the main stream and the other seeds' counters do not move. Check the other tallies still pass.
- `VariantTests.swift:428-434` ("A close", in the test at `:409`) removes the whole app 601 from `apps` and `runningPIDs`: that is now a quit, and `placesAnywhere(1)` reads `remembered`, so it fails. Keep app 601 in `apps` with no windows (and out of `windowList`) so the test still checks a close that forgets. Do not weaken it.
- `RandomEngineRun.persisted` (:836) re-derives the persisted part by hand; without zeroing the clock, written-vs-engine state comparison fails.
- `WorkspaceState ==` includes the clock. Tests that compare `decode(encode(state)) == state` pass only when the clock is empty or zeroed first.
- `Observed.swift:140-145`: a pid in `runningPIDs` but not in `apps` would count as gone under the `apps` rule. Production filters `apps` to regular apps (`LiveWindowSystem.swift:29`), and only those have tracked windows; fixtures set both together.
- `observe` runs `settle` before the gone loop, so an expired place and a same-observation quit of another app are separate; a window quit and expiry of its own place cannot coincide (the place is created in that loop).
- A place's member id must stay out of `nextIDs` reuse: ids are minted by counter, so no collision; invariant 13's second rule guards it.

## Defaults taken

- New invariant case is `waitingPlacesWellFormed`. `PlaceClock` is a struct in `WaitingPlace.swift`. In 01 its one stored property is `validUntil: [MemberID: Duration]`. `WorkspaceState.placeClock = PlaceClock()`, and `persistedPart` sets `state.placeClock = PlaceClock()`. 02 adds `closedAt: [MemberID: Duration]` and 06 adds `filled: [WindowKey: …]` as new properties of the struct. Names for 02/04/06 to extend.
- `WaitingPlace`, its memberwise init and fields, `WorkspaceState.waitingPlaces`, `PlaceClock` and `placeClock`, and the capture primitive are `package`. Tests import KokoCore without `@testable`, and 07's tests call the primitive. The synthesized memberwise init is internal, so write `package init` by hand.
- Quit while locked: nothing to do, since `observe` ignores the observation and the window stays tracked until the next unlocked one.
- A place is captured with `lastShown` for a parked window and the shown frame otherwise; title is `fingerprint.title` as is (may be nil).
- A decoded place whose owner workspace is missing is not repaired in the codec; invariant 13 reports it (tests only).
- Expiry compares `end <= observation.time`. A place with no clock entry is not expired; `relaunch` gives every loaded place one.
- W:165's "Eight invariants" becomes "The invariants" in the same edit, since the sentence now names invariant 13.

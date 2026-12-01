# Issue 06 discovery: a window that fills a place and vanishes during its app's start gives the place back

Pre-written against 4c3bf683 before the run; re-check every file:line in the Issue's worktree. Line numbers are main's, before Issues 01, 03 and 04, which move them. Builds on 01 (the transient place-clock field, the capture primitive, the gone-window branch in `WorkspaceState+WaitingPlaces.swift`, the settle step, provisional places), 03/04 (the fill on the launch and running paths, the "process differs" gate, the restore burst state and its open-at-`time` predicate). Symbols below marked "(from Issue NN)" do not exist on main: read them from the worktree and use their real names.

## Files that change

- `Sources/KokoCore/Workspace/WorkspaceState+Fill.swift` (from Issue 03/04): at every fill, on both paths, store the copy: the place's whole record plus its end of validity, keyed by the filling window's new `WindowKey`, written before the place and its clock are deleted. Window keys come from `mintWindowKey` (`IDCounters.swift:21-24`, never reused), so a stale entry cannot match another window.
- `Sources/KokoCore/Workspace/WaitingPlace.swift` (from Issue 01): `PlaceClock` gains a `package` property `filled: [WindowKey: …]` (the copied record and its end of validity). This is why `persistedPart` stays untouched.
- `Sources/KokoCore/Workspace/WorkspaceState+WaitingPlaces.swift` (from Issue 01): in the gone-window branch, before its provisional branch, the give-back rule; one helper that re-adds the place from the copy and deletes the entry.
- `Sources/KokoCore/Workspace/WorkspaceState+Observed.swift`: the call site is the gone loop (`:284-286`, `forgetWindow` per key of `decision.gone`, which has the tab-swap keys removed at `:184-220`). Do not add a hook here unless the branch cannot reach what it needs. The fill must see the returned place in the same `apply`: newcomers are matched at `:322-343`, after the gone loop, so the fill match must read `waitingPlaces` there, not in `decide` (`:128-229`). Issue 04 puts the fill first in that loop; confirm it matches there and not in `decide`.
- `Sources/KokoCore/Workspace/WorkspaceState.swift` and `Sources/KokoCore/RuntimeState/RuntimeStateChange.swift` (`persistedPart` `:23-33`, which today zeroes `drag`, `eligibility`, `focusedWindow` ...): the copy lives inside 01's place-clock field, which `persistedPart` already zeroes, so neither file changes and the Issue's Files line does not name them. Only a separate field (not planned) would need a `state.<field> = [:]` line there and an absent `CodingKeys` entry (see how `eligibility` is declared, `WorkspaceState.swift:24`).
- `Sources/KokoCore/Workspace/WorkspaceState+Membership.swift`: no change. Use 01's capture primitive only: it calls `remember(member)` in the owner before forgetting the other workspaces. Then insert the copied place instead of a provisional one. Never `forgetWindow` followed by `remember`: `forgetWindow` (`:115-125`) runs `forgetPlacements` in every workspace, the owner included, so a later `remember` finds no placement and writes nil into `remembered`.
- `Tests/KokoCoreTests/GiveBackTests.swift` (new).
- `docs/spec/windows-come-and-go.md`: heading "An app that quits: every window is forgotten" is at `:97` (04/01 rewrite it as "An app that quits leaves a waiting place", which must stay word for word: day-02's `asBuilt` and `scenario-list.test.ts` pin it); "An app that relaunches while koko runs" at `:105`. Add give-back and its limits to both, with an `Evidence:` line naming the GiveBackTests tests (format: `GiveBackTests."<name>"`, as `:14` and `:43` do).

## Plan

1. Tests first in `GiveBackTests`, one per Issue checkbox, run and see them fail (the first two need 04's fill, so they fail on the missing give-back, not on a build error). Commit.
2. Store the copy at both fill sites (launch path and running path), zeroed in `persistedPart` if separate. Test: the encode and `runtimeStateChange` `.none` test goes green. Commit.
3. The give-back branch: conditions in the Issue's order (copy entry, process alive by `processStartTolerance` `WorkspaceState+Relaunch.swift:6`, burst open at `time` by 04's predicate, still a member of the copied workspace); re-add the place with provisional off through 01's capture primitive (never `forgetWindow` then `remember`); drop the entry. Tests for the Capture fall-throughs (sent window, burst ended, process gone) go green with no extra code. Commit.
4. Docs, with evidence names matching the final test names. Run typecheck and the full suite (`swift build --build-tests && scripts/lint.sh` for typecheck, `swift test` for the suite, per `.agent-relay-lite/config.json`). Commit.

## Prior-art tests

- `Tests/KokoCoreTests/SeatsTests.swift`: `chrome(_:pid:)` binding (`:30`; process start is `pid * 10`, so pid 601 and 602 differ), `chromeApp(_:pid:)` (`:34`), `desk()` (`:45`, Chrome window 61 = key 1 = member 1), `put(... inZone:seats:)` (`:67`), the private `observe` (`:109`, builds `Fixtures.observation(displays:apps:)`; add a `time:` parameter, `Fixtures.observation` takes `time: Duration = .zero`, `Fixtures.swift:91`), `expectInvariantsHold` at every step (`Fixtures.swift:149`).
- Launch-panel pair to copy for the fill version: `SeatsTests.swift:262-286` (`inOneScan`), whose seat variants 04 moved past expiry.
- `Tests/KokoCoreTests/RelaunchTests.swift:49` and `:70` (launch path fixtures: persisted state, `bootSession`, same boot with matching or differing process start) for the "filled at koko's launch" test.
- `Tests/KokoCoreTests/RuntimeStateCodecTests.swift:166-181` (`runtimeStateChange(to:) == .none` for a transient field; `state` at `:12`) for the not-encoded test.
- 04's `FillWhileRunningTests` for the fixture that starts a restore burst and fills a place (from Issue 04).

## Risks

- The tab swap (`:184-220`) pairs one gone and one new window of a pid with the same size. A panel and a document window of equal size in one scan are a swap, so no give-back and no fill happens: right per the Issue notes, but the "panel closes as the document opens" test must use different sizes (as `SeatsTests.swift:262-286` does: `otherFrame` 800x500 vs `documentFrame` 586x488).
- Order: give-back must run after provisional settlement and expiry and before the fill match inside one `apply`. If 04's gate or candidate list is computed in `decide`, a place returned in `apply` is not yet visible to it; resolve by matching in `apply`.
- The member must keep its id through the give-back: the copy holds the member id. Use 01's capture primitive only: it calls `remember(member)` in the owner before forgetting the other workspaces. Then insert the copied place instead of a provisional one. Never `forgetWindow` followed by `remember`. Invariant 13 (from Issue 01) must hold after each step: the member is no workspace's member and is the place's.
- "Still a member of the place's workspace" compares the owner of the gone window's member (`owner(of:)` `Membership.swift:106`) with the copied workspace; a send keeps the member id, so compare workspaces, not ids.
- Window keys are not reused, but the entry must also go when the filled window is forgotten any other way (Capture, expiry, workspace delete): otherwise it is a leak, not a bug. Delete the entry in those paths only if 01/04 left no common exit.

## Defaults taken

- Give-back announces nothing and moves no focus (Issue notes).
- A copy whose validity already passed still returns the place; the next observation's expiry deletes it. No special case.
- The owner chose the extended give-back (a) on 2026-12-01; the tie-hold (b) is not built. See the Issue's "The extended give-back".
- A filled window keeps its process's burst open while it is tracked, and its departure time is recorded so the burst ends no earlier than `restoreBurstGapSeconds` after it (the Issue's "The burst stays open while a filled window lives").

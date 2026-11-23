VERDICT: APPROVED

# 07 review: a drop after a display change seen mid-drag breaks seatsInTheLayout

Reviewed `git diff main...HEAD` (aa5d0df..151d9de): `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift`, `Tests/KokoCoreTests/DisplayChangeKeepsWorkspacesTests.swift`, `Tests/KokoCoreTests/CrossingDisplaysTests.swift`, `docs/spec/displays.md`, plus the discovery record.

## Acceptance criteria

- [met] Test first: a fixed-sequence core test reproduces the `seatsInTheLayout` failure of a drop after a display change seen mid-drag, and passes after the fix. — `DisplayChangeKeepsWorkspacesTests."a replug seen mid-drag takes the held window's workspace to the AW2724HF, and a drop on a MacBook zone moves it into Workspace 1's zone"` (`DisplayChangeKeepsWorkspacesTests.swift:223-280`) is a fixed sequence (launch in A, unplug, grab Notes, replug with `isLeftMouseDown`, drop on a MacBook zone, settled observation) with no `RandomEvents`. Probe: with `WorkspaceState+Pointer.swift` set back to `main`, `scripts/test-file.sh Tests/KokoCoreTests/DisplayChangeKeepsWorkspacesTests.swift` exit 1 with `seatsInTheLayout: WorkspaceID(rawValue: 2) … seats zone 1`; with the branch's fix, exit 0 (21 tests). The test commit 76e6e08 precedes the fix commit 5c07be2. The relaunches the Issue's note lists are not in the sequence; the discovery's trace shows they only renumber keys, and the failure reproduces without them.
- [met] With the fix, `RandomSequenceTests` passes for the three seeds at `workspaceMove` weight 0.005 as well as 0.012. — At 0.012 (the tree): `scripts/test-file.sh Tests/KokoCoreTests/RandomSequenceTests.swift` exit 0, 4 tests. Probe with `RandomEvents.swift:232` set to `< 0.005` (reverted after): with the fix, exit 0, 4 tests; with the fix also reverted, exit 1 at `seed 1, step 4285 … seatsInTheLayout: WorkspaceID(rawValue: 4) … seats zone 5`, the Issue's exact failure. The worktree was clean again after both probes.

## Findings

1. **nit** — `Tests/KokoCoreTests/CrossingDisplaysTests.swift:482` — The branch changes the expectations of MVP 03 Issue 13's test (review nit 4, `.scratch/mvp-03-multi-display/work/13/review.md:23`), which pinned "the snap writes the zone into its owner". I confirm the change is right, not a weakening: with the fix reverted, the updated test fails `seatsInTheLayout` on A and B (`WorkspaceID 1 … zone 3`, `WorkspaceID 2 … zone 2`). The old expectation therefore pinned a state that breaks invariant 12, because the zone comes from the shown workspace's layout and not the owner's. The new version is stricter: it sets `isDeskReassertPending` so the faked state is legal, checks invariants before and after the drop, and checks the member id and the old owner's placements. The default chosen is to join the workspace shown there. That matches the overlay the user saw and the cross-display snap rule in `zones-drag-and-snap.md`. The other option, keeping the owner and making the drop free, is not chosen. Fix: none required; the owner may want to confirm the default.
2. **nit** — `Sources/KokoCore/Drag/WorkspaceState+Pointer.swift:108-113` — While a re-assert is pending, a ⇧ drop or a drop outside every zone on the window's own display still records a free placement in the window's own workspace on that display. The re-assert then takes the window to that workspace's new display. A zone drop at the same spot now keeps the window where it was dropped (in the workspace shown there). This asymmetry is pre-existing, breaks no invariant, and is out of the Issue's scope. The build report states it, but `docs/spec/displays.md:211` does not say what a free drop does in that state. Fix: optionally add one sentence to that paragraph, or file a follow-up if the owner wants the free drop to keep the window on the display where it was dropped.
3. **nit** — `Tests/KokoCoreTests/DisplayChangeKeepsWorkspacesTests.swift:226` — "Seen in `RandomSequenceTests`, seed 1." That is only true at `workspaceMove` weight 0.005. At the tree's 0.012, seed 1 does not reach this sequence, so a reader looking for it there will not find it. Fix: "seed 1 with the `workspaceMove` weight at 0.005", or drop the sentence.

## Correctness notes (no finding)

- The new condition `target.id != own.id || desk.shown[target.id] != workspaces[workspace].id` (`WorkspaceState+Pointer.swift:91`) is the old one whenever invariant 4 holds. An armed window is shown and not left alone (`grab(at:over:)`), so invariant 4 (`WorkspaceState+Invariants.swift:70-78`) makes its display show its workspace. A display that shows no workspace has no zones (`zones(on:)`), so the `nil` case cannot reach `cross`. Show all returns early.
- `cross` takes the `moveMember` branch here (target ≠ source), so the member keeps its id, leaves its old workspace's placements and `snap` writes into the workspace whose layout holds the zone. The new test checks the settled observation afterwards (re-assert cleared, Notes still in Workspace 1 at the left half on the MacBook).
- The spec paragraph (`docs/spec/displays.md:211`) states the rule and its multi-display status (core-tested on fixture A, not hand-checked), as the project memory requires. Its evidence line `WorkspaceState+Pointer.swift:88-96` matches the snap branch.
- No scope creep: one condition and its doc comment, one new test, one updated test, one spec paragraph.

## Checks run here

- Typecheck: `swift build --build-tests` exit 0; `scripts/lint.sh` exit 0.
- `scripts/test-file.sh`, each exit 0 on the branch: KokoCoreTests `DisplayChangeKeepsWorkspacesTests` (21), `CrossingDisplaysTests` (22), `DropTests` (14), `SeatsTests` (19), `RandomSequenceTests` (4), `DisplayChangeTests` (14), `InvariantTests` (31), `ZoneResizeTests` (15), `DragTrackerTests` (9), `MembersOnEveryDisplayTests` (24), `PutInZoneTests` (12); KokoPlatformTests `EnginePointerTests` (17), `EngineRandomSequenceTests` (3).
- Red probes (reverted, worktree clean after): fix reverted → `DisplayChangeKeepsWorkspacesTests` and `CrossingDisplaysTests` exit 1 on `seatsInTheLayout`; weight 0.005 → `RandomSequenceTests` exit 0 with the fix, exit 1 at seed 1 step 4285 without it.
- The test verdict rests on `DisplayChangeKeepsWorkspacesTests`, `CrossingDisplaysTests`, `RandomSequenceTests`, `DropTests`, `DragTrackerTests` and `EnginePointerTests` (the changed files and the tests of `WorkspaceState+Pointer.swift`), plus the others listed.
- Not run: the full suite (deliver's). Not hand-checked on multiple displays.

## Resolution

1. No change: the finding confirms the updated `CrossingDisplaysTests` expectation; the default (join the workspace shown there) stays for the owner to confirm.
2. Fixed: `docs/spec/displays.md` (the "A display change while you drag" paragraph) now says a ⇧ drop or a drop outside every zone on that display leaves the window free in its own workspace, and the re-assert then takes it to that workspace's display. No code change.
3. Fixed: the doc comment in `DisplayChangeKeepsWorkspacesTests.swift` now reads "seed 1 with the `workspaceMove` weight at 0.005".

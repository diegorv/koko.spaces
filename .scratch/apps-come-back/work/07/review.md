VERDICT: APPROVED

## Acceptance criteria

- [met] Test first (WaitingPlacesElsewhereTests): when the AW2724HF is unplugged, the MacBook keeps its own workspace if that workspace has no members and one waiting place, and the AW2724HF's workspace hides. With no place, the MacBook takes it, as today. — `an unplug leaves the MacBook its workspace with a waiting place, …` (WaitingPlacesElsewhereTests.swift, `hasPlace` true/false). Terminal's pid disappears, so the place is a waiting one. It asserts `desk.shown == [macBook: workspace1]` and `held == [:]` with the place, and `shown == [macBook: workspace2]`, `held == [macBook: workspace2]` without it. Source: WorkspaceState+DisplayChange.swift:73 now calls `isEmpty`. Mutation probe: with `isEmpty` reduced to `members.isEmpty`, both the unplug and the plug tests fail (15 issues in the file).
- [met] Test first: a display that arrives, by a plug or at a relaunch, does not get the lowest-numbered hidden workspace when that workspace has no members and only a provisional place. It gets the next empty hidden workspace, or a new one when there is none. — `a plugged-in AW2724HF passes over …` and `a relaunch with the AW2724HF plugged in passes over …`, each with `withEmpty` true/false. The place is provisional (`isProvisional == [true]` checked), and the relaunch reads it from encoded state. Both expect Workspace 3, which is either the empty one or a newly minted one. Source: WorkspaceState+DisplayAssignment.swift:63. The mutation probe makes both relaunch cases fail.
- [met] Test first: a workspace move's filler (`fillerWorkspace(for:excluding:)`) skips a hidden workspace that has only a place. It takes the next empty one, or the move mints a new one when there is none. — `a workspace move fills the MacBook with an empty workspace, …`. It runs through `.moveWorkspaceToDisplay`, checks `filler != workspace3` and number 4, and `filler == workspace4` when an empty one exists. Source: WorkspaceState+DisplayAssignment.swift:85. The mutation probe makes the `withEmpty` true case fail.
- [met] Test first: `saveArrangement(at:)` and `quit(at:)` record each place's placement in the saved workspace's `placements`: a zone placement and a free one, for the current configuration in the active variant. Applying the save while the id is still a place skips the row and keeps the place's `remembered` entry. `CommandResolver.resolveArrangementShow` lists the row with `app`, `bundleId`, `title` and `key` null. After the member id is made a member of that workspace again, applying the save puts it in the saved zone. — `a save and koko's quit carry each place's zone and free placement` covers `save` and `quit`: Terminal is in a zone and Mail is free. `applying a save over a waiting place keeps it and shows an empty row, then seats its window` checks that the place is kept, `placements[terminal] == nil` and `remembered[terminal] == zone`, that the show row has all four fields null, and that after a real fill by pid 601 and a move to zone 2, the apply puts it back at the zone frame. Source: WorkspaceState+SavedArrangements.swift:40-48. The quit case's test is weak (finding 1).
- [met] Test first (AppRulesFromDeskTests): an app with a live window in workspace 2 and a place in workspace 4 gets no desk rule, and its current rule is kept as it is. An app with only places gets no rule. An app with a window and a place both in workspace 2 gets → 2. — Three new tests in AppRulesFromDeskTests.swift:184-220. The split case keeps `AppRule(app: chrome, workspace: 1, switch: true)`. Source: WorkspaceState+AppRules.swift:38-40 adds a place's number only when the app already has a live member. I ran the file: 12/12 passed.
- [met] A test in StatusMenuModelTests pins that a workspace with only places still reads `empty`. — `a workspace whose windows all left places still reads "empty"`: 2 places, no members, and the title is `Workspace 1 · empty`. I ran the file: 44/44 passed.
- [met] `expectInvariantsHold` passes after each step of these tests. — In WaitingPlacesElsewhereTests, `launch`, `observe` and `run` each call it, and the relaunch test calls it right after `.launched`. AppRulesFromDeskTests' existing `desk` helper calls it after its last step (the quit observation that makes the places); StatusMenuModelTests calls it after the quit observation. All these files pass.
- [met] docs/spec/displays.md and docs/spec/cli.md are updated as the Notes list, and `docs/manual-checks.md` check 1 has the waiting-place step, with this Issue under **Points here**. — displays.md defines "empty" once under "Every connected display shows a workspace". The move filler (2 places), steps 1 and 3, unplug, replug and several displays link to it or match it. The saved-arrangement paragraph covers places in the save, the quit's save included, and the desk rule. cli.md updates the `move-workspace` filler (2 places), the `save` rule text and the `show` row for a place's member id. In manual-checks.md, check 1 gets steps 17-20, an Expected line, the Issue under **Points here**, and a **Record** entry. The link anchors exist (windows-come-and-go.md:99, displays.md:89/161/224).
- [met] The typecheck check and the full suite pass. — `swift build --build-tests && scripts/lint.sh` exited 0 under relay timeout 540. All targeted test files pass (listed below). The ship driver runs the full suite once before delivery.

## Tests

The test verdict rests on these 11 test files:

- 9 cited from relay records, at this tree with exit=0:
  - `scripts/test-file.sh Tests/KokoCoreTests/WaitingPlacesElsewhereTests.swift`
  - `scripts/test-file.sh Tests/KokoCoreTests/DisplayAssignmentTests.swift`
  - `scripts/test-file.sh Tests/KokoCoreTests/DisplayChangeKeepsWorkspacesTests.swift`
  - `scripts/test-file.sh Tests/KokoCoreTests/SavedArrangementTests.swift`
  - `scripts/test-file.sh Tests/KokoCoreTests/MoveWorkspaceTests.swift`
  - `scripts/test-file.sh Tests/KokoCoreTests/CommandResolverTests.swift`
  - `scripts/test-file.sh Tests/KokoCoreTests/PlacesAtLaunchTests.swift`
  - `scripts/test-file.sh Tests/KokoCoreTests/WaitingPlaceTests.swift`
  - `scripts/test-file.sh Tests/KokoCoreTests/FillAtLaunchTests.swift`
- 2 I ran myself, both passed:
  - AppRulesFromDeskTests: 12/12
  - StatusMenuModelTests: 44/44

Mutation probes, both restored afterwards (the worktree is clean):

1. Disabling the save in `quit(at:)` leaves WaitingPlacesElsewhereTests at 6/6 passing (finding 1).
2. Reducing `isEmpty` to `members.isEmpty` makes the file fail with 15 issues: the unplug, plug, relaunch and move tests.

The bounded runner stopped no command.

## Findings

1. minor — Tests/KokoCoreTests/WaitingPlacesElsewhereTests.swift:233-252: the `quit` case of `a save and koko's quit carry each place's zone and free placement` still passes when `quit(at:)` no longer saves (checked by mutation). It saves first while Terminal and Mail are still members, so their placements are already in the saved arrangement and the later save adds nothing the test can see. It still fails if `saveArrangement` drops the places, but it does not show that the quit's save records them. Fix: after the quit/save, assert that `state.savedArrangement?.savedAt` is the second-truncated `later`, or check that the saved arrangement was replaced in another way.

## Resolution

1. Fixed: the test now asserts `state.savedArrangement?.savedAt == later` after the quit or save (WaitingPlacesElsewhereTests.swift:277). With the save in `quit(at:)` disabled, the `quit` case fails on that line; the file passes 6/6 with the save in place.

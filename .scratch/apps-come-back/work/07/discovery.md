# Issue 07 discovery: a workspace with waiting places stays reserved through display changes, saves and rules

Pre-written against 4c3bf683 before the run; re-check every file:line in the Issue's worktree. Runs after 04, 06 and 10, so fills, give-back and the activation guard are on main, but it needs only Issue 01: it gives `WorkspaceState.waitingPlaces` (from Issue 01), the record in `WaitingPlace.swift` with its owner-workspace field, bundle id, member id and provisional flag (from Issue 01), the capture primitive taking a tracked window, the kind and the validity (from Issue 01), and the transient `PlaceClock`, whose `validUntil` is keyed by member id (from Issue 01). The record, `waitingPlaces` and the capture primitive are `package` (from Issue 01), so the tests here, which import KokoCore without `@testable`, can call the primitive. Read the exact field names in `WaitingPlace.swift` first. Issue 05 can run alongside and edits `WorkspaceState.swift`: do not touch it, nor `WorkspaceState+WaitingPlaces.swift`. Issue 01 makes provisional places from a window closed while its app runs; a test can also build one with the primitive.

## Files that change

- `Sources/KokoCore/Workspace/WorkspaceState+DisplayAssignment.swift`
  - New helper, say `func isEmpty(_ workspace: Workspace) -> Bool`, next to `isHidden` (:96): `workspace.members.isEmpty` and no place in `waitingPlaces` whose owner is `workspace.id`. Both kinds count, so no kind check.
  - `assignWorkspacesToDisplays` (:25), :63 `lowestHiddenWorkspace(where: { $0.members.isEmpty && !isReturning($0.id) })` becomes `isEmpty($0)`.
  - `fillerWorkspace(for:excluding:)` (:77), :84 `workspace.members.isEmpty` in the second clause. The replug fill (:47) and `moveWorkspaceToDisplay` (`WorkspaceState+MoveWorkspace.swift:55`) call it, so they need no edit.
  - Doc comments: :18 ("hidden workspace with no members"), :74 ("lowest-numbered empty one").
- `Sources/KokoCore/Workspace/WorkspaceState+DisplayChange.swift`: `adoptDisplays` :73 `workspaces.first(where: { $0.id == own })?.members.isEmpty == true` becomes `.map(isEmpty) == true`. Doc :10-12 ("one showing a workspace with no members").
- `Sources/KokoCore/Workspace/WorkspaceState+SavedArrangements.swift`: `saveArrangement(at:)` (:26-45), the `workspaces.map` at :35-40. After taking `workspace.arrangements[configuration]`, for each place owned by that workspace set `arrangement.placements[place.member] = arrangement.remembered[place.member]` when non-nil. `Workspace.remember(member)` with no exception moves the active variant's placement into `remembered` too (`Workspace.swift:70-78`), so it is there. `quit(at:)` (`WorkspaceState+Relaunch.swift:219`) calls the same function; its `!windows.isEmpty` guard stays. `restore` (:107) needs no edit: :177 drops placements of non-members, :178 keeps the live `remembered`. Update the `saveArrangement` doc (:17-25).
- `Sources/KokoCore/Workspace/WorkspaceState+AppRules.swift`: `appRulesFromDesk(mergedInto:)` (:29-44). After the members loop (:31-36), for each place whose app is already a key of `numbers`, insert its owner's `number`. Never create a key from a place, so an app with only places gets none. Update the doc (:17-28: "windows ... are all in one numbered workspace" becomes windows and places).
- Tests: new `Tests/KokoCoreTests/WaitingPlacesElsewhereTests.swift`; `AppRulesFromDeskTests.swift`; `StatusMenuModelTests.swift`.
- Docs: `docs/spec/displays.md`: define "empty" once in "Every connected display shows a workspace" (:167-170; :169 "with no windows"), then match :93, :105, :167 and :228-230; :39 for the save. `docs/spec/cli.md`: :711 (`save`), :715 (`show`), :130 and :928 ("empty"). `docs/manual-checks.md` check 1 (:40-77): a waiting-place step in Steps and Expected, this Issue under **Points here**, its result under **Record**.
- Unchanged and pinned by a test: `StatusMenuModel.swift:279-280` (`workspace.members.count`, "empty"). `SavedArrangementDetail.swift:215-232` already prints `app`, `bundleId`, `title`, `key` as null when `now?.members[member]` is nil (:217).

## Plan

1. Test first, display emptiness (`WaitingPlacesElsewhereTests`): three tests (unplug takeover, arriving display, move filler) and the no-place controls. Watch them fail, add the helper and the three call sites, update the doc comments. Commit.
2. Test first, saves: save and `quit(at:)` carry a zone and a free placement; apply while still a place keeps the `remembered` entry; `resolveArrangementShow` row with nulls; after making the id a member again, apply puts it in the saved zone. Then the `saveArrangement` change. Commit.
3. Test first, `AppRulesFromDeskTests` (window ws 2 and place ws 4 gives none and keeps the current rule; only places gives none; window and place both in 2 gives → 2) and the `StatusMenuModelTests` pin, then the `appRulesFromDesk` change. Commit.
4. Docs (displays.md, cli.md). Commit. Run typecheck and the full suite.

## Prior-art tests

- Unplug takeover: `DisplayChangeKeepsWorkspacesTests.swift:603-617` (MacBook's workspace empty takes the other's); its private `launch`/`observe`/`world` (:81-122, :155) cannot be reused from another file, so copy the shape into the new file. Build state with `Fixtures.launchedState(displays: Fixtures.arrangementA, apps:)`, unplug by `.observed(Fixtures.observation(displays: [Fixtures.arrangementA[0]], the MacBook alone (`macBookAlone`, `DisplayChangeKeepsWorkspacesTests.swift:16`), apps:))` (`Fixtures.swift:89`). `Fixtures.macBookID`/`externalID` (:21-22).
- Arriving display and filler: `DisplayAssignmentTests.swift:28-58` (`withoutTheExternalEntry`, `addWorkspace(withMember:)` builds a parked member with a tracked window), the filler test :122-155 (`state.desk.returning[external] = workspace1`; `assignWorkspacesToDisplays()`). For a place: make the hidden workspace hold a parked member, then capture it with Issue 01's primitive. `Member(... fingerprint: nil)` at :47 breaks when Issue 09 lands; keep the helper small.
- Save and quit: `SavedArrangementTests.swift:40-90` (`state(_:active:profiles:)`, private `observe`), `:506-528` (quit replaces the saved arrangement). Drop Notes' app from `apps` (pid gone) to get a waiting place from the quit path. The helpers are private, so either copy them or add the tests to this file and list it under Files.
- App rules: `AppRulesFromDeskTests.swift:36-60` (`desk(_:highest:sent:observedAfter:)`). For a waiting place beside a live window of the same bundle id, use two pids with that bundle id, send the second pid's window to workspace 4, then observe without that pid (`observedAfter`).
- Status menu: `StatusMenuModelTests.swift:436-441` (`launchedState`), `:20-28` (`row`), `onMain`.
- `expectInvariantsHold` (`Fixtures.swift:149`) after every step.

## Risks

- `decide` adopts displays (`WorkspaceState+Observed.swift:118`, `assignWorkspacesToDisplays` follows at :120) before `apply` captures gone windows, so an unplug and a quit in one observation takeover-check before the place exists. Only a relaunch (places on disk before `observe`, `WorkspaceState+Relaunch.swift:75-87`) and a place from an earlier observation are covered. Do not reorder; say so in the Comments.
- `saveArrangement` must not leave a stale `remembered` copy that restore trusts: restore overwrites `remembered` with the live one (:178), so the saved copy is inert. Do not clear it.
- A place with a nil owner `number` adds `nil` to the app's set (`Set<Int?>`), as an unnumbered member does: the app is split, no rule.
- The quit-save guard `!windows.isEmpty` means the save helps only while some window remains: a logout that emptied the whole desk still saves nothing. Left as the Issue says.
- Test helpers are `private` in their files (`DisplayChangeKeepsWorkspacesTests`, `SavedArrangementTests`, `DisplayAssignmentTests`): copy the shape into `WaitingPlacesElsewhereTests`, and leave those files out of **Files:**. Issue 09 removes `Member.fingerprint` and makes `Member.window` non-optional, so a copied `Member(... fingerprint: nil)` (`DisplayAssignmentTests.swift:47`) is adjusted there.
- Other readers of "no members" are not emptiness decisions (grep `members.isEmpty` in Sources finds only the three sites above).

## Defaults taken

- Helper named `isEmpty(_:)` in `WorkspaceState+DisplayAssignment.swift`, both kinds of place counted.
- A place with no placement for the current configuration in the active variant adds nothing to the save.
- The `appRulesFromDesk` place loop reads `waitingPlaces` directly, with no liveness check (a place is never tied to a live window).
- `koko arrangement show` needs no code change; the test pins it.

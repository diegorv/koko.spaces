# 07: A workspace with waiting places stays reserved through display changes, saves and rules

**What to build:** Waiting and provisional places (Issue 01's `WorkspaceState.waitingPlaces`) count in three places that today read only members. This implements the spec's "Places elsewhere in koko": "Empty workspaces", "Saved arrangements" and "App rules from the desk" (ADR-0015).

After a reboot, capture empties every workspace before the first observation. Today a display that arrives late at login would take a workspace whose windows are about to come back. A quit-save taken while some window remains would record a desk the quit wave depleted. A save would write a rule for an app that has a window in one workspace and a place in another.

**Empty workspaces.** A workspace is empty when it has no members and no place, waiting or provisional. One helper answers this, in `WorkspaceState+DisplayAssignment.swift`, and the three emptiness checks that pick what a display shows call it:
- `WorkspaceState+DisplayChange.swift:73`, the survivor takeover: a remaining display whose workspace has a place keeps it, and the lost workspace goes to the next display that qualifies, or hides.
- `WorkspaceState+DisplayAssignment.swift:63`, the lowest-numbered empty hidden workspace a display without one gets. This covers a monitor that arrives and a replug at a relaunch, which reads no preference.
- `WorkspaceState+DisplayAssignment.swift:84`, the filler a workspace move leaves (`fillerWorkspace(for:excluding:)`, ADR-0014). The replug fill at `:47` uses the same function.

This amends the "empty" of ADR-0010, of ADR-0011's 2026-11-28 amendment and of ADR-0014. ADR-0015 already records the amendment.

**Saved arrangements.** `saveArrangement(at:)` (`WorkspaceState+SavedArrangements.swift:26-45`) copies each place's placement into the saved workspace's `placements`, under the place's member id: the placement in its owner workspace's active variant for the current configuration, read from that arrangement's `remembered`. The quit's save calls the same function (`WorkspaceState+Relaunch.swift:219`). The restore needs no change: it drops placements of ids that are not members (`:177`) and keeps the live `remembered` (`:178`). `koko arrangement show` already lists such a row with `app`, `bundleId`, `title` and `key` null (`Sources/KokoCore/Command/SavedArrangementDetail.swift:215-232`).

**App rules from the desk.** In `appRulesFromDesk(mergedInto:)` (`WorkspaceState+AppRules.swift:29-44`), each place adds its workspace's number to its app's set of numbers. A place never creates a desk rule on its own: only an app with at least one live window gets one. So an app with a window in workspace 2 and a place in workspace 4 is split and gets no desk rule. An app with only places gets none either. In both cases its current rule is kept as it is, as for any app the desk gives no rule (settings-ux-redesign Issue 02). The `App rules: <n> from the desk` count (`CommandResolver.swift:962`) follows from this with no change.

**Unchanged:** the status menu still reads `empty` for a workspace with only places (`StatusMenuModel.swift:279-280`), and the bar lists apps with windows only.

**Files:** Sources/KokoCore/Workspace/WorkspaceState+DisplayChange.swift,Sources/KokoCore/Workspace/WorkspaceState+DisplayAssignment.swift,Sources/KokoCore/Workspace/WorkspaceState+SavedArrangements.swift,Sources/KokoCore/Workspace/WorkspaceState+AppRules.swift,Tests/KokoCoreTests/WaitingPlacesElsewhereTests.swift,Tests/KokoCoreTests/AppRulesFromDeskTests.swift,Tests/KokoCoreTests/StatusMenuModelTests.swift,docs/spec/displays.md,docs/spec/cli.md,docs/manual-checks.md

**Blocked by:** 04

**Status:** resolved

**Notes:**

- The emptiness helper stays in `WorkspaceState+DisplayAssignment.swift`. Issue 05 edits `WorkspaceState.swift` and can run alongside this Issue (neither waits on the other), so this Issue must not touch it, nor `WorkspaceState+WaitingPlaces.swift`. Read the place's owner workspace through the field Issue 01 gives the record.
- Update the doc comments that define "empty" as "no members": `WorkspaceState+DisplayChange.swift:10-11` ("one showing a workspace with no members"), `WorkspaceState+DisplayAssignment.swift:18` ("the lowest-numbered hidden workspace with no members") and `:74` ("the lowest-numbered empty one").
- A test that needs a provisional place builds it with Issue 01's capture primitive and the provisional kind, so its placements are in `remembered` and invariant 13 holds. A waiting place comes from a quit observation through Issue 01's path.
- The save copies only from the owner workspace's active variant for `currentConfiguration`. A place with no placement there adds nothing. The quit's `!windows.isEmpty` guard (`WorkspaceState+Relaunch.swift:219`) and the resolver's empty-desk refusal (`CommandResolver.swift:957-961`) stay as they are. A desk with places and no window is still not saved.
- 03 and 04 have merged, so a test can bring the member back with a real fill: a window of the app's new process arriving inside its burst. Making the member id a member again by hand also works (drop the place, `recall` the member, and add a member with that id and a new tracked window); either way, the restore must bring the window back to its zone.
- Places of both kinds count in `appRulesFromDesk`. Issue 01 gives a window with no bundle id no place, so the existing empty-bundle-id guard does not need to cover places.
- displays.md: define "empty" once, as a workspace with no members and no waiting or provisional place (ADR-0015). The step list in "Every connected display shows a workspace" (:167-170) is a good home for it. Make the other mentions match it or link to it: :93 and :105 (the move's filler), :167 (step 1's fill), :169 ("with no windows"), and :228-230 (unplug, replug, several displays). In "A saved arrangement per profile and monitor combination" (:39), say that the save, the quit's save included, carries each place's placement, and that the desk's rule needs every window and every place of the app in one numbered workspace.
- cli.md: in `koko arrangement` `save` (:711), the desk gives a rule only to an app whose windows and places are all in one numbered workspace, and an app with only places gets none. In `show` (:715), "a member gone since" includes a waiting place's member id. The move filler text at :130 and :928 says "empty" and should match displays.md's meaning.
- The tests copy the shape of the private helpers they need (`observe`, `launch`, `world` in `DisplayChangeKeepsWorkspacesTests.swift`; `state`, `observe` in `SavedArrangementTests.swift`; the hidden-workspace builder in `DisplayAssignmentTests.swift`) into `WaitingPlacesElsewhereTests.swift`. They are `private` in their files, and those files stay out of **Files:**.
- Known gap, not fixed here: `decide` adopts the displays (`WorkspaceState+Observed.swift:118`) before `apply` captures gone windows, so an unplug and a quit in one observation run the takeover check before the place exists. A place from an earlier observation, or one on disk before a relaunch, is covered. Do not reorder; say so in the Comments.
- `docs/manual-checks.md` check 1 (unplug and replug the AW2724HF) gains a step: before the unplug, the MacBook shows a workspace whose only window was closed by quitting its app with ⌘Q less than 10 min before, and the Expected list says the MacBook keeps that workspace and the AW2724HF's workspace hides. Add this Issue to check 1's **Points here** and the step's result to its **Record**. The repo rule (`docs/agents/issue-tracker.md`) is that desk behaviour only hands can check points at a written check. The file is in 04's and 08's Files too, so 07 does not run beside them.
- Must not include: any fill, `koko state` or Settings changes (Issue 08), ADR status lines (done in the spec commit).

- [x] Test first (WaitingPlacesElsewhereTests): when the AW2724HF is unplugged, the MacBook keeps its own workspace if that workspace has no members and one waiting place, and the AW2724HF's workspace hides. With no place, the MacBook takes it, as today.
- [x] Test first: a display that arrives, by a plug or at a relaunch, does not get the lowest-numbered hidden workspace when that workspace has no members and only a provisional place. It gets the next empty hidden workspace, or a new one when there is none.
- [x] Test first: a workspace move's filler (`fillerWorkspace(for:excluding:)`) skips a hidden workspace that has only a place. It takes the next empty one, or the move mints a new one when there is none.
- [x] Test first: `saveArrangement(at:)` and `quit(at:)` record each place's placement in the saved workspace's `placements`: a zone placement and a free one, for the current configuration in the active variant. Applying the save while the id is still a place skips the row and keeps the place's `remembered` entry. `CommandResolver.resolveArrangementShow` lists the row with `app`, `bundleId`, `title` and `key` null. After the member id is made a member of that workspace again, applying the save puts it in the saved zone.
- [x] Test first (AppRulesFromDeskTests): an app with a live window in workspace 2 and a place in workspace 4 gets no desk rule, and its current rule is kept as it is. An app with only places gets no rule. An app with a window and a place both in workspace 2 gets → 2.
- [x] A test in StatusMenuModelTests pins that a workspace with only places still reads `empty`.
- [x] `expectInvariantsHold` passes after each step of these tests.
- [x] docs/spec/displays.md and docs/spec/cli.md are updated as the Notes list, and `docs/manual-checks.md` check 1 has the waiting-place step, with this Issue under **Points here**.
- [x] The typecheck check and the full suite pass.

E2E: day, displays-01

## Manual checks

- `docs/manual-checks.md` check 1, the waiting-place step this Issue adds, after install: the MacBook shows a workspace whose only window was closed by quitting its app with ⌘Q less than 10 min before. On the unplug, the MacBook keeps that workspace and the AW2724HF's workspace hides.

## Comments

- 2026-12-01, owner: the gap in the Notes (an unplug and a quit in one observation run the takeover check before the place exists) is accepted for v1. Do not reorder `decide` and `apply`.
- 2026-12-01: Issue 10 was closed `wontfix`, so this Issue no longer waits on it.

- 2026-12-01, branch `issue/07-a-workspace-with-waiting-places-is-kept`: docs(apps-come-back): re-check Issue 07's discovery against main; feat: a workspace with a place is not empty, and a save keeps each place's placement; feat: a place splits its app's desk rule across workspaces; test: a workspace with only places still reads empty in the status menu; docs: a workspace with a waiting place is not empty, and saves carry places; test: shorten a waiting-place save test name to the line limit; docs(apps-come-back): review Issue 07; test: check that koko's quit replaces the saved arrangement; docs(apps-come-back): resolve Issue 07 review; docs(apps-come-back): re-review Issue 07. Deliver: Review round 1 (claude): APPROVED, with one minor finding. Fixed finding 1 (minor, WaitingPlacesElsewhereTests.swift): the quit case of `a save and koko's quit carry each place's zone and free placement` now asserts `state.savedArrangement?.savedAt == later` after the quit or save. With the save in `quit(at:)` disabled, the quit case fails on that line (mutation reverted afterwards). There were no nits. Checks: WaitingPlacesElsewhereTests 6/6 passed. Typecheck and lint exit 0. Tests: exit=0 at 8971a2f2 (log /Users/diegorv/Dev/workspace-ai/koko-spaces-workspace/koko-spaces-github.worktrees/test-logs/apps-come-back/07-deliver.log). Reviews: round 1: APPROVED (.scratch/apps-come-back/work/07/review.md, by claude); round 2: APPROVED (.scratch/apps-come-back/work/07/review-2.md, by claude).

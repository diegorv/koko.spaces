# 06 discovery: keep a skipped slot on its current workspace

At `4c3bf683480d41c25b445d5cd9ddebd6da56ea2e`, save a desk showing workspace A with its second variant, show B there, delete or rename A's saved variant, then apply the arrangement. The reducer selects A, updates the previous workspace and may park B's window. It then announces that A was skipped. The contract says this slot keeps B. The same ordering applies when a monitor combination returns. See `docs/spec/displays.md:43` and `Sources/KokoCore/Workspace/WorkspaceState+SavedArrangements.swift:63-81,99-122,139-160`.

The existing replug test checks the warning and the surviving variant's layout. Its setup never requires a different workspace to remain on the skipped slot (`Tests/KokoCoreTests/SavedArrangementTests.swift:189-209`). The direct causal trace and independent test design are in [evidence.md](evidence.md) and [validation.md](validation.md).

## Files that change

- `Sources/KokoCore/Workspace/WorkspaceState+SavedArrangements.swift`, `restore(_:)`: resolve the saved entries first, protect the displays of skipped entries for the whole assignment pass, then apply valid layouts.
- `Tests/KokoCoreTests/SavedArrangementTests.swift`: extend the reducer fixtures for explicit Apply, indirect exchanges, partial restore and replug. Reuse `state(_:)`, `observe(_:in:apps:)`, `announcements(_:)` and `expectInvariantsHold`.
- `docs/spec/displays.md`, saved-arrangement behavior and evidence: add the contested-display example and reference the new regressions. The present skip guarantee already covers the direct case.

## Plan (test first, one commit each)

1. **Resolve saved variants before changing a slot.** In the single-panel fixture create “Stacked” in A and save. Create B on the panel, send Terminal to B using `.sendWindow(terminalKey, to: B)`, then remove “Stacked” from hidden A. Record the shown and previous workspace, B's window visibility, the surviving layout of A and the saved payload. Send `.applyArrangement`. Require B to remain shown, its previous value preserved and Terminal to stay visible. Reject any park of Terminal. Require the unchanged surviving layout and saved payload, exactly one existing warning naming A/Stacked, and valid invariants. Cover a renamed variant with `.nameVariant(_:to:in:)`. To fix direct assignment, traverse `saved.workspaces` in saved order before writing `desk`. Resolve each workspace by ID and its variant by exact saved name. Collect the existing warning text once for each missing workspace or variant. Keep an ordered list of valid entries with their workspace/variant indices for the layout pass and a set of valid workspace IDs for slot lookup. Apply existing member filtering, slot remapping, remembered placements and `activateVariant` to those entries.
2. **Protect the source of an indirect exchange.** Save panel=A/Stacked, DELL=B. Swap the two shown workspaces and delete A's saved variant. Apply with panel=B and DELL=A. A direct destination guard still allows DELL to take B from the panel. Assert both assignments remain and each workspace is shown at most once. Repeat with the missing variant on the DELL to catch ordering dependencies. Before the display loop, derive a fixed set of protected displays from `saved.shown`, the connected slots and failed target resolution. Do not write those displays. When a valid slot would claim its target from a protected display, skip that assignment too. Existing ordering and exchanges among eligible displays stay in place. Only actual assignment changes may clear held state, become previous or enter `endModes(changing:)`.
3. **Continue independent work and exercise the shared replug path.** Save panel=A/Stacked and DELL=B, then display new C and D respectively. Alter B's active variant after saving so restoration is observable. With “Stacked” missing from A, apply. Expect panel=C with its existing previous/held state, DELL=B with previous D, and B's saved variant and layout restored. In one case keep a build session on the panel and check it survives. Exercise the conflict from step 2 with a changed valid layout for B as well. B keeps its display and receives its saved layout. Checks on visibility must allow legitimate frame changes. For automatic apply, unplug the DELL, leave a new C on the panel, and reconnect it after invalidating the saved variant. Ensure the returning DELL has no claim on C. Assert the panel keeps C, the expected warning is emitted and the DELL receives its eligible assignment. Update the display spec with this policy and test evidence.

Future focused verification is `swift test --filter SavedArrangementTests`. Include the existing positive cases for a saved name whose index shifted (line 211), a missing snapshot (line 255), a deleted workspace (line 316) and a fully valid swap (line 334). For two missing entries, require the lines in the final HUD announcement to follow `saved.workspaces` order. The existing CLI test at `Tests/KokoPlatformTests/EngineArrangementTests.swift:116` covers a valid apply through the Engine.

## Defaults taken

- A skipped slot retains the assignment it had at entry to `restore(_:)`. On reconnect, this is the state **after** normal display adoption and workspace assignment. Each connected display has one workspace, and a shown workspace belongs to exactly one display (`docs/adr/0010-a-workspace-per-display.md`).
- If an eligible slot requests the occupant of a protected display, preserve the protected assignment and leave that request unfulfilled. Continue restoring other feasible assignments and all valid saved layouts, including layouts of hidden workspaces. The existing warning identifies the missing saved entry once. The fix does not add an extra warning for a valid layout that was applied.
- Apply still calls `reassertDeskOnNewDisplays()`, which may issue a restore to a shown window or end Show All (`WorkspaceState+DisplayChange.swift:197-212`). The regression assertions concern which workspace is shown and whether its member was incorrectly parked.
- No implementation blocker. Issues 01 and 05 touch adjacent saved-arrangement code. Review shared-file hunks during integration. This fix works with ordinary slot names and the existing storage format.

## Risks / not done

- The ordering is verified by reading source and tests. Actual HUD rendering, AX parking and focus on physical monitors were not observed. No tests or E2E were run for this discovery.
- The future owner-run `displays-01` scenario covers switching and exchanging workspaces on real displays. The proposed reducer regressions cover Apply or replug after invalidating a saved variant, which the current scenario does not exercise.

## Re-check at build (main `4a54ca73`)

- `git diff 4c3bf683 HEAD` is empty for `Sources/KokoCore/Workspace/`, `SavedArrangementTests.swift` and `docs/spec/displays.md`: every file:line above still holds. Issues 01, 02 and 08 merged since touch none of them.
- Protected displays: a connected display whose slot's saved target is a deleted workspace or a workspace whose saved variant is missing. A slot with no saved target keeps today's behavior (it is not written directly, and is not newly protected), since the Issue's promise covers skipped entries only.
- Build mode in tests: `.focusDisplay(panel.id)` then `.setBuildMode(true)`; `desk.buildDisplay` is the observable.

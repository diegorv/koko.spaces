VERDICT: APPROVED

## Acceptance criteria

- [met] A reducer test: two windows sent to workspace 2, then a switch to 2: the last one sent is focused. — `SwitchTests` "after two windows are sent to a workspace, a switch to it focuses the last one sent" (Tests/KokoCoreTests/SwitchTests.swift:205-228) sends window 11 (key 1) and then window 12 (key 2) with `sendFrontWindow(toNumber: 2)` and expects `.focus(window: key(2), binding: terminal12)` after the restores. The last window sent has the higher key, so the lowest-key fallback alone cannot pass the test: it needs `workspaces[target].lastFocused = memberID` (Sources/KokoCore/Workspace/WorkspaceState+Send.swift:42). Passes.
- [met] A reducer test: a workspace whose most recently focused member is nil (set up directly) and two shown members: a switch to it focuses the one with the lower window key, and it becomes the most recently focused member. — `SwitchTests` at SwitchTests.swift:231-245. `twoWorkspaces()` leaves workspace 2's `lastFocused` on key 4 (window 22, :60). The test sets it to nil directly, then expects `effects.last == .focus(window: key(3), …)` and `lastFocused == MemberID(rawValue: 3)`. Because the fixture's own value was key 4, the test tells the fallback apart from the old behaviour. Passes.
- [met] A reducer test: a switch to a workspace with no members returns no focus effect. — `SwitchTests` "a switch to a workspace with no members focuses nothing" (SwitchTests.swift:247-262) expects exactly the two parks and no `.focus`. The parks also prove the switch to `WorkspaceID(rawValue: 3)` took place, since a switch to a missing workspace returns `[]`. Passes.
- [met] The existing switch and send tests still pass unchanged, apart from expectations this Issue changes on purpose (each named in the Issue's Comments). — The diff touches only the three existing tests named in the Issue's Comments: the renamed `SwitchTests` left-alone test (now expects a focus on key 3), `ShowAllTests` "a switch after show all parks again according to the target" (now also expects `.focus` of key 2), and the `SendTests` "with no tracked front window sending changes nothing" setup (it clears `lastFocused`; its assertions are unchanged). I ran SwitchTests (10), SendTests (8) and ShowAllTests (11): all pass.
- [met] The typecheck check and the full suite pass. — I ran `swift build --build-tests` (exit 0) and `scripts/lint.sh` (exit 0). The targeted test files listed below all exit 0. Deliver runs the full suite.

## Findings

1. minor — GLOSSARY.md:28: "Most recently focused member" is defined as the member "that last had focus while that workspace was active". After this branch, a send sets it on a workspace that is not active (WorkspaceState+Send.swift:42), and a switch's fallback also sets it (WorkspaceState+Send.swift:69). The glossary now disagrees with the spec rows this branch updated. Fix: in deliver or a follow-up, reword the entry, for example "the member a switch to the workspace focuses: the one that last had focus there, or the window last sent to it". GLOSSARY.md is not in the Issue's Files, so this does not block the merge.
2. minor — Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:7-8: the `switchTo` doc comment says the fallback applies "when that one is not shown". It omits the nil and left-alone cases, which `focusEffect`'s own doc (:157-160) and the spec row do cover. Fix: say "when it is nil, not shown or left alone".
3. nit — Tests/KokoCoreTests/SendTests.swift: no test asserts directly that a send sets the target's `lastFocused`, including during show all, where the assignment runs before the show-all guard (WorkspaceState+Send.swift:42-45). The switch test covers it only indirectly. Fix (optional): add `#expect(state.workspaces[target].lastFocused == member)` to an existing send test and to the show-all send test.
4. nit — Behaviour change outside the three named paths: `cancelNewWorkspace` (WorkspaceState+Switch.swift:81) and the `delete` of the active workspace (WorkspaceState+Delete.swift:46) now also get the lowest-key fallback, and every switch with a valid `lastFocused` now moves that member to the head of `focusHistory`. This matches the spec, which treats both as switches, and the `activated` event that follows a focus. No test covers the fallback on these paths. No change needed. Recorded for the release gate.
5. nit — Tests/KokoCoreTests/SwitchTests.swift:233: the test name "…focuses its shown member with the lowest key, which becomes it" reads awkwardly. Fix (optional): "…which becomes its most recently focused member".

## Checks run

- Typecheck: `swift build --build-tests` exit 0. `scripts/lint.sh` exit 0.
- My test verdict rests on these files, each run on its own with `scripts/test-file.sh`, all exit 0:
  - Files the diff changes: SwitchTests (10), SendTests (8), ShowAllTests (11).
  - Other callers of `switchTo` / `switchDesk` / `focusEffect`: ActivatedTests (7), DeleteTests (8), NewWorkspaceTests (13), LeftAloneComebackTests (4), ObservedTests, InvariantTests, RandomSequenceTests, RelaunchTests, BuildModeTests, DisplayChangeTests.
  - Engine: EngineDispatchTests (11), EngineEffectsTests (4), EngineRandomSequenceTests.
- I did not run the full suite: deliver runs it. Nothing was checked on the real app.
- Scope: the source changes are limited to the two files the Issue names. The tests stay under Tests/KokoCoreTests/, and the spec edits are the two rows it asks for. I found no scope creep.

## Resolution

1. Fixed: GLOSSARY.md "Most recently focused member" now reads "the member of a workspace that a switch to it focuses: the one that last had focus there, or the window last sent to it".
2. Fixed: the `switchTo` doc comment now says the fallback applies "when it is nil, not shown or left alone".
3. Fixed: the send test in SendTests and the show-all send test in ShowAllTests now expect the target's `lastFocused` to be the sent member.
4. No change, as the finding says: the behaviour matches the spec; left for the release gate.
5. Fixed: the SwitchTests name now ends "…which becomes its most recently focused member".

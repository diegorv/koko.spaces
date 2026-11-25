VERDICT: APPROVED

Re-review, round 2, of fix commit f858602d (`git diff 6601dad7..HEAD`).

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | minor | resolved (with gaps, new findings 1 and 2) | `WorkspaceState+DisplayAssignment.swift:52` skips `isReturning` workspaces in the assignment rule's empty pick, and `:66-68` skips them in both `fillerWorkspace` picks. The new test `DisplayChangeKeepsWorkspacesTests."a display plugged in while the AW2724HF is gone gets a new workspace, not the AW2724HF's returning one"` covers the exact path the review gave. Before the fix the new display took the empty hidden Workspace 2, so `#expect(right != workspace2)` would fail. It passes now. The `fillerWorkspace` half has no test (new finding 1). |
| 2 | minor | resolved | The review offered a doc fix as one option. `docs/spec/displays.md:190` and `docs/spec/persistence-and-recovery.md:239` now say a replug seen at a relaunch reads no preference, because the settings arrive after the launch observation. |
| 3 | minor | resolved | Two new tests on the three-display fixture. `."⌃⌥⌘N on the MacBook that took a gone display's workspace ends the hold, and the replug takes it back"` expects `held == [:]` after ⌃⌥⌘N and the workspace taken back at the replug. `."a swap after the MacBook took a gone display's workspace leaves it where the swap put it at the replug"` expects `held == [:]` after the swap, and Workspace 3 stays on the AW2724HF. Each would fail if its `desk.held[...] = nil` line were removed, because the replug would then take the workspace back from the display that still holds it. Both pass. |
| 4 | minor | rejection stands | The review marked this fix optional. The bump is accepted knowingly. `RandomSequenceTests` passes here at HEAD (exit 0, 38.8 s, 3 seeds), and it asserts every counter `> 0`. |
| 5 | minor | rejection stands | No code change. The Issue body points to the move's full fill rule ("as workspace-move-swap Issue 01's source display does"), and the Issue's Comments (2026-11-25, build) record this reading. The owner confirming it at delivery is a courtesy: the Issue does not require that approval. |
| 6 | nit | resolved | `docs/spec/displays.md:71` says "three readers" and names the replug fill. The evidence line at `:73` no longer says no rule reads the preference at a display change. `docs/adr/0011-a-workspace-may-prefer-a-display.md:14` names the replug fill as the exception. |
| 7 | nit | resolved | `docs/spec/persistence-and-recovery.md:11` and `:123` name `held`. The doc comment of `RuntimeStateCodec.decode` (`RuntimeStateCodec.swift:53-54`) names `desk.held`. |

## Acceptance criteria

- [met] Core: replug with the old workspace hidden → taken back (unchanged; test). Taken by a survivor at unplug and not switched since → taken back (unchanged): the flap test (`DisplayChangeKeepsWorkspacesTests` ~:206), the lid close/open test (~:477) and the mid-drag replug test (~:230) pass unchanged. Owner switched or moved it to another display during the absence → stays, and the returning display shows the first hidden workspace whose preferred display it is, else a new empty one (core tests, including a takeover followed by a switch away and back on the survivor, which counts as the owner's). `DisplayAssignmentTests` ~:99-114 changes because the decision changed: say so in Comments. — The fix only adds tests to `DisplayChangeKeepsWorkspacesTests`, at :353-433. It changes or removes no existing test line, so the flap, mid-drag and lid tests are still untouched. `DisplayChangeKeepsWorkspacesTests` and `DisplayAssignmentTests` pass, along with the other targeted suites (see Checks). The `isReturning` exclusion only narrows which hidden workspaces can fill a display, and the takeback paths at :24-37 are unchanged. The fallback's reuse of an empty hidden workspace is still the Issue body's reading (previous finding 5).
- [met] `previous`, `returning` and the takeover mark stay consistent (InvariantTests: the mark names a connected display that shows the marked workspace, and that workspace is a gone display's `returning` one); `RandomSequenceTests` counters still fire. — `InvariantTests` passes. `scripts/test-file.sh Tests/KokoCoreTests/RandomSequenceTests.swift` passes at HEAD (exit 0, 4 tests). Its counters are asserted `> 0` on all 3 seeds.
- [met] Docs: amend ADR-0010 (Decision bullet 8, with the date and the owner's reason: a command does what it says; bullet 7 is unchanged), `docs/spec/displays.md` (Plugging a display back in), GLOSSARY if "returning" is defined there. — The fix commit leaves ADR-0010 and GLOSSARY as round 1 approved them. `docs/spec/displays.md:134` (assignment step 2) and `:190` (Plugging a display back in) describe the returning-workspace exclusion and the relaunch case. The move section at `:61` does not mention the exclusion (new finding 1).
- [met] `swift test`, `cd e2e && bun test && bun run typecheck` pass. — The full suite is deliver's to run. The targeted Swift tests pass (see Checks). The fix touches no e2e code. `swift build --build-tests && scripts/lint.sh` exits 0.

## Checks run in this re-review

- Typecheck: `swift build --build-tests && scripts/lint.sh` exits 0.
- `swift test --skip-build --filter` exits 0. Each of these suites reports passed, and the last summary line reads 303 tests: DisplayAssignmentTests, DisplayChangeKeepsWorkspacesTests (including the 3 new tests), InvariantTests, RuntimeStateCodecTests, MoveWorkspaceTests, SwitchTests, DisplayChangeTests, NewWorkspaceTests, OwnerDisplayChangeTests, MembersOnEveryDisplayTests, DeleteTests, RelaunchTests, AppRulesTests, EngineEveryDisplayTests, EngineSettingsTests, OtherDisplayWorkspaceTests and FocusedDisplaySwitchTests.
- `scripts/test-file.sh Tests/KokoCoreTests/RandomSequenceTests.swift` exits 0.
- The runner stopped no command at its bound (no exit 124).
- Not run: the full suite (deliver's), `cd e2e && bun run typecheck` (no e2e change since round 1) and two monitors by hand (owner-only).

## Findings

1. **minor**, `Sources/KokoCore/Workspace/WorkspaceState+DisplayAssignment.swift:66-68`, with `WorkspaceState+MoveWorkspace.swift:55` and `docs/spec/displays.md:61`: the `!isReturning` checks in `fillerWorkspace` have no test.
   - `fillerWorkspace` serves the replug's kept-elsewhere fill and every workspace move. The new test only exercises the assignment rule's step-2 pick (`:52`), so deleting either `!isReturning` in `fillerWorkspace` fails no test.
   - The check also changes what a workspace move leaves on its source. ⌃⌥⌘⇧→ while a display is gone no longer fills the source with that display's returning workspace, even one that prefers the source. The move section of the spec (`displays.md:61`) still gives the old fill order. Only the doc comment at `MoveWorkspace.swift:29` mentions the change.
   - Fix: add a core test that makes a move fill skip a gone display's returning workspace, and the same for a kept-elsewhere replug fill if cheap. Add the exclusion to the move's fill list in `displays.md:61`.
2. **minor**, `Sources/KokoCore/Workspace/WorkspaceState+Delete.swift:26` and `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift:178`: two commands can still show a gone display's returning workspace on a survivor without a hold, and the replug then leaves it there.
   - The delete's fallback destination (`lowestHiddenWorkspace(where: { $0.id != keep })`) and Cancel's fallback (`lowestHiddenWorkspace()`) can both pick it. Example: while the AW2724HF is gone, the owner deletes the MacBook's shown workspace and its `previous` is not hidden.
   - On main the replug took that workspace back. On this branch it counts as kept elsewhere.
   - The owner ran the command but did not pick that workspace, and the Issue lists only "a switch on that display, or a workspace move". This is the same class as round 1's finding 1 on a narrower path. The fix report names it as not changed.
   - Fix: exclude `isReturning` workspaces from both fallbacks (the delete still needs a destination when only returning ones are hidden), or have the owner confirm at delivery that a delete or Cancel counts as the owner putting the workspace there.

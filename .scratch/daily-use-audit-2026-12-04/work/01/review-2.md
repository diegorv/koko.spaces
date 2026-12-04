VERDICT: APPROVED

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | minor | resolved | The close branch of `activate` (Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:59-67) now calls `focusShownMember(ofWorkspaceAt:preferring: focusHistory)` for the workspace shown on the closed window's display. `focusShownMember` (WorkspaceState+Send.swift:182-199) takes the first preferred member that is shown and not left alone, else the lowest key, and the branch returns `[.activateKoko]` when nothing is shown. It returns `[]` when the display shows no workspace, the same as `focusEffect`. The new test "…goes to the most recently focused of several windows shown here" (ActivatedTests.swift:261-293) focuses Mail 32 (key 4) and then 33 (key 5), so the lowest-key fallback would pick the wrong window. Mutation: with `preferring: []` the test fails at :291 (`effects == [.focus(window: key(5), …)]`); restored, all 18 ActivatedTests pass. Keeping `focusEffect` unchanged leaves the switch behavior that SwitchTests pins alone, which is the right scope. |
| 2 | nit | resolved | docs/spec/switching-and-show-all.md:159 now says the report before the scan focuses the closing window, the workspace's most recently focused member. It also states the close handoff's focus choice. The evidence line at :161 names the new test. |

## Acceptance criteria re-checked

- [met] A test in the same file adds a shown Mail window 32 to workspace 2, as the minimize handoff test does. After the same close and activation it expects `[.focus(window: key(4), binding: mail32)]` and workspace 2 still shown on main. It fails before the fix and passes after. — The test is unchanged by the fix and passes at HEAD. With Mail 32 as the only other shown member, the focus-history preference and the lowest key pick the same window.
- [met] In `activate`, a parked window of the app whose focused window just closed takes the handoff branch in both the normal view and build mode, before the shown-sibling, build and switch branches. The two existing minimize handoff tests pass unchanged. — The close check still sits right after the minimize check and before `shownActiveMember` (WorkspaceState+Activated.swift:59-67). The minimize branch still uses `focusEffect`. The fix diff adds lines to ActivatedTests and changes none, and all 18 pass, including the build-mode case.
- [met] In docs/spec/switching-and-show-all.md the handoff section covers a closed focused window as well as a minimized one and cites the new tests as evidence. Its heading is unchanged, so the links to it (lines 307 and 308 there, and docs/spec/cli.md:374) still resolve. — Only :159 and :161 changed. The heading is untouched, and :161 cites all five close tests.
- [met] `scripts/test-file.sh Tests/KokoCoreTests/ActivatedTests.swift` passes. `swift test` passes with the existing tests of ObservedTests, FocusedDisplaySwitchTests, MembersOnEveryDisplayTests, RuntimeStateCodecTests, EngineDispatchTests and RandomSequenceTests unchanged. — ActivatedTests 18/18, exit 0, run by me. I also ran ObservedTests (43/43), FocusedDisplaySwitchTests (18/18) and RandomSequenceTests (4/4), all exit 0. The fix touches no test file other than ActivatedTests.swift and only adds lines to it. The full `swift test` is the ship driver's to run.

## Checks run

- `relay check-records`: no record of this tree, so I cited 0 test files from records and ran 4.
- Typecheck `swift build --build-tests && scripts/lint.sh`: exit 0.
- Test files: ActivatedTests, ObservedTests, FocusedDisplaySwitchTests and RandomSequenceTests, all exit 0.
- Mutation: changing `preferring: focusHistory` to `preferring: []` makes the new test fail. I undid it from a saved copy, and `git status` was clean afterward.
- No command hit the runner's bound (no exit 124).
- Scope: the fix commit touches only WorkspaceState+Activated.swift, ActivatedTests.swift, the spec paragraph and review.md (its Resolution). All are in the Issue's Files or are workflow records.

## Findings

1. nit — Sources/KokoCore/Workspace/WorkspaceState+Activated.swift:62-66. The close branch repeats `focusEffect`'s shown-workspace lookup and its `.activateKoko` fallback, and only the preference list differs. Giving `focusEffect` a `preferring:` parameter (default: the workspace's `lastFocused`) would avoid the copy. This is structure only and changes no behavior.

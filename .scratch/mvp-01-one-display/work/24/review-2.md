VERDICT: APPROVED

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | minor | resolved | GLOSSARY.md:28 now reads "the member of a workspace that a switch to it focuses: the one that last had focus there, or the window last sent to it". That matches the spec rows for `switchTo(b)` (spec.md:265) and `sendFrontWindow(n)` (spec.md:271), and the code: `workspaces[target].lastFocused = memberID` (WorkspaceState+Send.swift:42) and the fallback in `focusShownMember` (WorkspaceState+Send.swift:66). Its second sentence is unchanged and still true. It is a docs-only change, so no test is needed. |
| 2 | minor | resolved | The `switchTo` doc comment (WorkspaceState+Switch.swift:7-9) now says "when it is nil, not shown or left alone, its shown member with the lowest window key". That agrees with `focusEffect`'s doc (:157-160) and with `focusShownMember`, which leaves out nil, unshown and left-alone members. It is a comment-only change. |
| 3 | nit | resolved | SendTests.swift:96 adds `#expect(target.lastFocused == member(1))` to "sending moves the front window to the workspace at its frame…". ShowAllTests.swift:200 adds `#expect(target.lastFocused == member.id)` to the show-all send test, which covers the assignment that runs before the show-all guard (WorkspaceState+Send.swift:42-45). Both assertions depend on the line at Send.swift:42: the source sets nothing else on the target. Both files pass. |
| 4 | nit | rejection stands | The finding itself asked for no change. Treating `cancelNewWorkspace` and the deletion of the active workspace as switches matches the spec. It is still recorded for the release gate. |
| 5 | nit | resolved | SwitchTests.swift:233 now ends "…which becomes its most recently focused member". Only the name changed, and the test body is the same. |

## Acceptance criteria re-checked

- [met] The existing switch and send tests still pass unchanged, apart from expectations this Issue changes on purpose (each named in the Issue's Comments). — The fix commit cff6400 only adds two `#expect` lines, in SendTests and ShowAllTests, and renames one test that this branch added. It removes and weakens no assertion. SwitchTests (10), SendTests (8) and ShowAllTests (11) each exit 0 with `scripts/test-file.sh`.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 and `scripts/lint.sh` exit 0. The targeted test files of the code the branch changes pass: SwitchTests, SendTests and ShowAllTests. Deliver runs the full suite.

## Findings

None open or new.

## Checks run

- Typecheck: `swift build --build-tests` exit 0. `scripts/lint.sh` exit 0.
- Tests: `scripts/test-file.sh` exit 0 for Tests/KokoCoreTests/SwitchTests.swift (10), SendTests.swift (8) and ShowAllTests.swift (11).
- Scope: cff6400 touches GLOSSARY.md, the doc comment in WorkspaceState+Switch.swift, the three test files and the review file. The GLOSSARY.md edit is outside the Issue's Files, but round 1 asked for it, so it is not scope creep. No behaviour changed in the source.
- Not run: the full suite (deliver runs it) and the real app.

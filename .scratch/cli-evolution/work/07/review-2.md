VERDICT: APPROVED

## Previous findings

| # | Severity | Finding | Status | Evidence |
|---|----------|---------|--------|----------|
| 1 | minor | docs/spec/workspaces.md:27 cited test names but no source file | resolved | `75a5c6d` adds `Sources/KokoCore/Workspace/WorkspaceState+Switch.swift` (`createWorkspace(named:on:)`) to the parenthesis at `:27`. The function is at `WorkspaceState+Switch.swift:96`, so the citation is correct. |
| 2 | nit | docs/spec/cli.md:253 said `RandomEngineRun` sends only switches | resolved | `:253` now says "`sendCommand`, which sends `koko switch` and `koko new` at any step". This matches the earlier review's reading of `RandomEngineRun.swift`. |
| 3 | nit | no test for the guard in `createWorkspace` against a display that shows nothing | resolved | `NewWorkspaceTests."createWorkspace on a display that shows no workspace mints nothing"` (`Tests/KokoCoreTests/NewWorkspaceTests.swift:571-579`). The test does reach the guard: `TwoDisplayDesk.macBook` is in `displays`, so `connected(display)` (`WorkspaceState+Handle.swift:135-137`) passes the MacBook through to `createWorkspace(named:on:)`. `desk.shown[macBook] = nil` then trips the guard at `WorkspaceState+Switch.swift:97`. Without the guard, `mintWorkspace` would add a workspace and `state == before` would fail. So the test can only pass while the guard is there. It passes in this re-review. |

## Acceptance criteria re-checked

- [met] Test first: every case named in Notes fails before the change and passes after. — The fix only adds a case. No existing case changed (the `75a5c6d` diff to `NewWorkspaceTests.swift` is 11 added lines after the last case). `scripts/test-file.sh Tests/KokoCoreTests/NewWorkspaceTests.swift` exits 0, and the new case passes.
- [met] Guard (passes before and after): the existing `NewWorkspaceTests`, `OtherDisplayWorkspaceTests`, `NamePromptModelTests` and `SwitchTests` cases pass unchanged. ⌃⌥⌘N and the menu's New workspace still open the prompt and enter build mode. — The fix changed no existing test and no source code. The `NewWorkspaceTests` file exits 0. The other three files and `newWorkspace()` are untouched since round 1, where all of them passed.
- [met] `docs/spec/cli.md` gains `new`: its flags, the numbering and name rules, the reply's `workspace`, the dry run, and that it opens no prompt and enters no build mode. — The fix only rewords the Busy states evidence at `:253`. The `### koko new` section verified in round 1 is unchanged.
- [met] `docs/spec/workspaces.md`: the intro (`:3`) and the numbering section (`:27`) say that `koko new` creates a workspace without the prompt, shown at once on the display it names. Add a link to `docs/spec/cli.md`, with the evidence (files and test names). — `:27` now cites the source file and `createWorkspace(named:on:)` along with the two test names and the `cli.md#koko-new` link. `:3` is unchanged from round 1.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 and `scripts/lint.sh` exit 0, both run in this re-review. The targeted test file `NewWorkspaceTests` exits 0. Running the full `swift test` is deliver's job.

## Findings

None open, none new.

## Checks run in this re-review

- Fix diff: `git diff a4b8026..HEAD`, outside `.scratch/`, touches only `Tests/KokoCoreTests/NewWorkspaceTests.swift` (one added test), `docs/spec/cli.md` (one line) and `docs/spec/workspaces.md` (one line). It changes no source code, weakens or deletes no test, and adds nothing out of scope.
- Typecheck: `swift build --build-tests` exit 0 and `scripts/lint.sh` exit 0.
- `scripts/test-file.sh Tests/KokoCoreTests/NewWorkspaceTests.swift` exit 0, read from its own exit status.
- The worktree was clean before this file was written.

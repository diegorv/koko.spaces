VERDICT: APPROVED

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | major | resolved | `docs/spec/menu-bar-and-login.md:189` now says the other display's Delete row is enabled while there are more workspaces than displays and that deleting it switches that display alone, keeps "core-tested on arrangement A; not checked by hand", and links `workspaces.md#delete--deletes-any-workspace-after-a-confirmation`, which matches the heading `### Delete ▸ deletes any workspace after a confirmation` (`workspaces.md:115`). The "(until MVP 03 Issue 10)" sentence at `:76` is gone. `:78` cites `:189-195`, which is the `.deleteMenu` block in `StatusMenuModel.swift`, and the renamed `OtherDisplayWorkspaceTests` name exists in that file. A search of `docs/spec` for "refused"/"disabled" near another display, the external or the AW2724HF finds only the "no more workspaces than displays" refusal. |
| 2 | major | resolved | `docs/spec/switching-and-show-all.md:193,195` match the code: a send during show all to a shown workspace gives the restore at once (`WorkspaceState+Send.swift:53-56`), a send to a hidden one returns `[]` (`:57-58`), and a hidden delete in show all returns `bringOnto(here, …)` for windows on another display only (`WorkspaceState+Delete.swift:72-73,85-93`). `:209` names deleting any shown workspace, still marked untested from show all. Its anchor `workspaces.md#left-alone-windows-and-a-delete-during-show-all` matches `### Left-alone windows, and a delete during show all` (`workspaces.md:154`), and `send-and-hotkeys.md#sending-during-show-all` matches `:159`. Every test name cited at `:199` and `:215` exists in `SendTests`, `DeleteTests` or `MembersOnEveryDisplayTests`. |
| 3 | minor | resolved | The Issue's `## Comments` now has a Build comment that gives the old and new names of the five tests. The new names exist in `OtherDisplayWorkspaceTests`, `MainDisplayReadsTests` and `MembersOnEveryDisplayTests`. It also records the `crossDisplaySends` and counter outcome. |
| 4 | nit | resolved | `RandomEvents.deletionDisplay` (`Tests/KokoCoreTests/Support/RandomEvents.swift:244-253`) draws from `escapes`. It names no display 70% of the time, a connected display 20% and a gone `DisplayID` 10%, which reaches the `Handle` fallback (`WorkspaceState+Handle.swift:74-76`). No counter, seed, run length or `#expect` changed: the fix commits touch no test file other than `RandomEvents.swift`. `RandomSequenceTests` still expects `crossDisplaySends > 0` and `deletes > 0` for every seed (`:245`, `:254`), and both random test files pass. |

## Acceptance criteria re-checked

- [met] Test first: the refusal at `workspaces.count == displays.count` still passes in StatusMenuModelTests and BuildModePanelModelTests, and with more workspaces than displays the Delete row of the AW's workspace is enabled. — No fix commit touches these tests or `StatusMenuModel.swift`. The spec now describes the row as enabled (`menu-bar-and-login.md:189`), which matches `StatusMenuModel.swift:189-195`. The test result from round 1 stands, and the build in this round compiles them.
- [met] Test first: RandomEvents draws sends to workspaces shown on another display. A `crossDisplaySends` counter in RandomSequenceTests is expected > 0 for every seed, like the existing `sends` counter. — `RandomSequenceTests.swift:245` is unchanged. With the new `deletionDisplay` draw from `escapes`, `scripts/test-file.sh Tests/KokoCoreTests/RandomSequenceTests.swift` exits 0 (4 tests) and `Tests/KokoPlatformTests/EngineRandomSequenceTests.swift` exits 0. Both were run in this review.
- [met] docs/spec/send-and-hotkeys.md, docs/spec/workspaces.md and docs/spec/displays.md state the per-display send, delete and cycle rules, each with its multi-display status. No spec file still says that sending to or deleting the external's workspace is refused. — The three files were already correct in round 1. The two stale files are fixed (`menu-bar-and-login.md:76,189`, `switching-and-show-all.md:193,195,209`). A search of `docs/spec` finds no remaining refusal of a send to, or a delete of, the other display's workspace (only `workspaces.md:134,181` and `build-mode-and-templates.md:175`, which give the count refusal).
- [not met] Manual check after install (owner, MacBook plus AW2724HF; recorded in Comments): in arrangement A, ⌃⌥⌘⇧n twice from the MacBook sends two windows to the AW's workspace, both appear on the AW, and the keyboard stays on the MacBook. `scripts/smoke.sh prompts` and `race` pass in A, and `displays` passes in A and B. — Only the owner can run it, after deliver installs the build. Comments do not record it yet. It does not hold back the verdict.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 with 0 warnings, and `scripts/lint.sh` exit 0, both run in this review. The test files the fixes change pass: `RandomSequenceTests` and `EngineRandomSequenceTests`, each exit 0. The full suite is deliver's to run.

## Findings

1. **nit** (pre-existing, not from this branch): `docs/spec/menu-bar-and-login.md:70` and `:102`. These lines cite `StatusMenuModel.swift:180-191` and `:191`, but the `.deleteMenu` block is now at `:186-196` and `items += unavailableHotkeys…` is at `:197`. Neither the branch nor the fixes changed these lines, and their numbers were already off on `main`. Fix (optional, outside this Issue): update the line numbers in a later docs pass.

## Checks run in this review

- `swift build --build-tests`: exit 0, 0 warnings. `scripts/lint.sh`: exit 0.
- `scripts/test-file.sh Tests/KokoCoreTests/RandomSequenceTests.swift`: exit 0, 4 tests passed.
- `scripts/test-file.sh Tests/KokoPlatformTests/EngineRandomSequenceTests.swift`: exit 0.
- The fix diff (`0a9f8e9..HEAD`) changes no source code. It touches two spec files, `RandomEvents.swift`, the Issue file and `review.md`. No test was weakened or deleted, and there is no scope creep.
- I checked the Markdown anchors against the GitHub heading rule by hand. I did not run them through a renderer.

## Resolution

1. nit (stale `StatusMenuModel.swift` line citations in `docs/spec/menu-bar-and-login.md:70,102`): not fixed in this Issue. The lines are pre-existing (already off on `main`), neither the branch nor its fixes touch them, and the review marks the fix optional and outside this Issue. Left for a later docs pass.

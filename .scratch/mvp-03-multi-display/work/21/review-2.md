VERDICT: APPROVED

## Previous findings

| # | Severity | Status | Evidence |
|---|----------|--------|----------|
| 1 | major | resolved | `CrossingDisplaysTests."an observation that still reports the window just sent in front keeps the keyboard on the display sent from"` (`Tests/KokoCoreTests/CrossingDisplaysTests.swift:753`, A and B) sends Terminal to the AW2724HF's workspace, then feeds an observation with Terminal frontmost, then koko's activation, and expects `focusedDisplay == macBook` after each. I removed `window.key != focusedWindow` from `takeFrontmostFocus` (`WorkspaceState+Observed.swift:432`) in the worktree: this test failed, and it was the only failing test in CrossingDisplaysTests. I restored the source with `git checkout`. The fix step dropped the second suggested case (switch to an empty workspace), and its reason holds: the switch parks the front window, so the `case .shown` guard decides it, and review 1 found that guard covered. |
| 2 | minor | resolved | `CrossingDisplaysTests."a window dropped onto the other display without the keyboard takes it from the observation that follows"` (`:785`, A and B): Notes keeps the focus through Terminal's ⇧-drop (`#expect(state.focusedWindow == notesKey)`). The next observation reports Terminal frontmost, and `expectTheKeyboardFollows` then checks the hand-over and the send back. I replaced the `takeFrontmostFocus` call at `:213` with a no-op: this test and the original frontmost test failed. Source restored. Run 2 stays in the open hand check (`docs/spec/send-and-hotkeys.md:125`). |
| 3 | minor | resolved | `docs/spec/send-and-hotkeys.md:123` now states the limit. It matches the code: newcomers join at `WorkspaceState+Observed.swift:231-233`, after the check at `:213`. Leaving out the optional code change is reasonable, since it would be a behavior change beyond the Issue. |
| 4 | minor | resolved | `docs/spec/send-and-hotkeys.md:113` now reads "not simply whatever macOS has in front: a window koko does not track or one that is parked never counts". It lists the observation as a fourth way the front window updates, with an anchor link to the next behavior, and both new tests are added to the evidence at `:125`. |
| 5 | nit | rejection stands | The fix step left this optional nit out because it would change the trigger timing of a passing Issue 18 test. That holds, and nothing under `Tests/KokoPlatformTests` changed in this round. |

## Acceptance criteria re-checked

- [met] Test first: the same for run 2 (click, drag, drop on the other display), where the send sends the dragged window and not the other display's previous most recent member. — The Engine replay at `EngineEveryDisplayTests.swift:454` is unchanged and passes (8 tests, exit 0). The new core test covers the post-drop path that had no test before, and it fails when the rule is removed (mutation above).
- [met] docs/spec/send-and-hotkeys.md states what the rule reads, with its evidence. — `:113` and `:123` now state the observation path and its limit. `:125` cites the code lines (`:213-217` and `:418-437` still match the file; `takeFrontmostFocus` is at `:429-437`) and all the tests.
- [not met] Manual check after install (agent on the owner's Mac, arrangement A; recorded in Comments): runs 1 and 2 send Terminal back. `scripts/smoke.sh displays` passes in A and B. — Still not run. Nothing is installed and nothing is recorded under the Issue's Comments. It needs the owner's Mac after install, so it is deliver's or the owner's to do.
- [met] The typecheck check and the full suite pass. — I ran `swift build --build-tests` (exit 0, 0 warnings) and `scripts/lint.sh` (exit 0). `scripts/test-file.sh Tests/KokoCoreTests/CrossingDisplaysTests.swift` exited 0 (22 tests) and `scripts/test-file.sh Tests/KokoPlatformTests/EngineEveryDisplayTests.swift` exited 0 (8 tests). The full suite is deliver's to run.

## Findings

No findings are open or new.

## Other checks

- The fix commits (151b618, a1fa5c2, 3ffcd32, b1595e4) touch only `Tests/KokoCoreTests/CrossingDisplaysTests.swift`, `docs/spec/send-and-hotkeys.md` and the review file. Nothing under `Sources` changed and no test was removed or weakened, so there is no scope creep.
- I ran mutations in the worktree and restored the source with `git checkout` after each. `git status` was clean before this file.
- Not checked: the full suite (deliver's to run) and the real-Mac runs 1 and 2 (the open manual criterion).

VERDICT: APPROVED

## Previous findings

| # | Severity | Status | Evidence |
|---|---|---|---|
| 1 | major | resolved | `followDesktopClick` (Sources/KokoCore/Workspace/WorkspaceState+Observed.swift:449-462) runs on settled observations after `takeFrontmostFocus` (:213-216). It sets `desktopClickSawNoTrackedFront` on a scan with no tracked window in front, and clears `desktopClickDisplay` on a later scan that names a tracked one. Every mouse-down on a display resets the flag (WorkspaceState+Pointer.swift:17). The flag is only read while `desktopClickDisplay` is set (guard at :450), so a stale value after a switch or relaunch is harmless. New rows: `FocusedDisplayTests` "after a bare-desktop click and ⌘Tab to a tracked window, an untracked activation keeps its display" (a dialog, a send) and `EngineEveryDisplayTests` "after a bare-desktop click and ⌘Tab back, a send that activates koko keeps the display sent from". I checked out the test commit f46ec49 in a throwaway worktree (since removed). `FocusedDisplayTests` exited 1 with both rows failing at :228. `EngineEveryDisplayTests` exited 1, failing at :665 and :675. All other tests in both files passed there. At HEAD both files exit 0, and the original Engine test's two rows still pass. Between 511f8f1 and HEAD, no existing test was changed or deleted: the test diffs only add lines. The leftover race (⌘Tab before any Finder scan) is recorded as a known limitation at docs/spec/switching-and-show-all.md:38. |
| 2 | minor | resolved | docs/spec/switching-and-show-all.md:34 now names every activation that restores the clicked display (no tracked window: Finder with no window, koko, a dialog or panel, a windowless app), how long that lasts (the scan rule) and what else ends it. These match `activate`'s untracked branch (WorkspaceState+Activated.swift:33-36) and the clears in Pointer, Switch and Relaunch. docs/spec/send-and-hotkeys.md:113 records the exception with a link, so it no longer contradicts owner answer 5 (:121). |
| 3 | nit | resolved | The doc of `desktopClickDisplay` (Sources/KokoCore/Workspace/WorkspaceState.swift:37-50) lists every way it ends: the scan rule, a mouse-down on a window, a switch, `newWorkspace`, `cancelNewWorkspace`, a relaunch, and the display going away. The new flag has its own doc (:51-54), and `persistedPart` resets it (RuntimeStateChange.swift:30), covered by `RuntimeStateCodecTests` "a bare-desktop click and the readings after it are no runtime state change". |
| 4 | nit | resolved | The finding allowed a dedicated sweep for the rest. I checked the refreshed citations against HEAD: send-and-hotkeys.md:115 (`WorkspaceState+Activated.swift:20-36` is the doc and the untracked branch, `:59-69` is `markFocused`), focus-border.md:37 (`:38-43`, branch 1), focus-border.md:45 (`:29-36`, the untracked branch), and switching-and-show-all.md:42 (`WorkspaceState.swift:29-54`, `:100-102`, `Pointer.swift:13-18`, `Activated.swift:33-36`, `Observed.swift:449-462`). Each points at the code it names. |

## Acceptance criteria

- [met] Test first (SW-20): an Engine test with T3 Code's window focused on the MacBook, a pointer down and up on the AW's bare desktop, Finder's activation with no window and the post-scan activation in the platform's order: ⌃⌥⌘ and a hidden workspace's number then switches the AW only. It fails before the fix. — `EngineEveryDisplayTests` "a click on the other display's bare desktop then a hotkey switches that display alone" is unchanged by the fixes and still passes at HEAD (`scripts/test-file.sh` exit 0, 10 tests). The first review established that it fails before the fix, at eee268a.
- [met] The cases that work today keep working: a click on a window on either display, ⌘Tab, and a desktop click with Finder or koko in front. — The regression from finding 1 is gone. After a desktop click and ⌘Tab to a MacBook window, a dialog or koko's activation after a send keeps the MacBook focused (the new core and Engine rows, red before the fix and green at HEAD). FocusedDisplayTests, FocusedDisplaySwitchTests, ActivatedTests, SendTests, SwitchTests, EnginePointerTests, EngineEveryDisplayTests, EngineObservingTests and the random-sequence files all exit 0 at HEAD.
- [met] docs/spec/switching-and-show-all.md states the rule and its evidence. — :34 states the rule and exactly when the exception applies and ends, :36 the real-Mac evidence, :38 the known limitation including the ⌘Tab race, and :42 the evidence, with the new test names and citations checked against HEAD.
- [not met] Manual check after install (agent on the owner's Mac, arrangement A; recorded in Comments): with T3 Code focused on the MacBook, a click on the AW's bare desktop then ⌃⌥⌘ and a hidden number switches the AW only, 4 runs out of 4; `scripts/smoke.sh displays` passes in A and B. — Still not run, and the Issue's Comments section is empty. This is a step for after install (deliver or the owner) and does not block approval.
- [met] The typecheck check and the full suite pass. — I ran both at HEAD (458cc9d): `swift build --build-tests` exit 0 and `scripts/lint.sh` exit 0. All the targeted test files listed below exit 0. The full suite is deliver's to run.

## Findings

None open or new.

Things I looked for and did not count as findings:
- Real-Mac assumption: the fix assumes the first settled scan after a bare-desktop click reads Finder (or nothing tracked) in front. Nobody has probed this on the Mac. If a tracked window is read in front before any Finder scan, the click is kept, which is the original behavior. If Finder is never read in front, nothing ends early. The worst case is the known-limitation drift, not a new failure. The manual check after install covers it.
- Unsettled scans (for example during a desk reassert) skip `followDesktopClick`, so the click can outlast them. They also skip `takeFrontmostFocus`, so the two stay consistent.
- WorkspaceState+Activated.swift:22 has an uneven line wrap left by the doc edit (95 characters, within lint). Not worth a change.

## Checks I ran

- At HEAD 458cc9d: `swift build --build-tests` exit 0 and `scripts/lint.sh` exit 0.
- `scripts/test-file.sh` at HEAD, each read from its own exit status, all exit 0:
  - KokoCoreTests: FocusedDisplayTests (7 tests), RuntimeStateCodecTests (25), FocusedDisplaySwitchTests, ActivatedTests, SwitchTests, SendTests, DragTrackerTests, DisplayChangeTests, DisplayChangeKeepsWorkspacesTests, RelaunchTests, NewWorkspaceTests, CrossingDisplaysTests, ObservedTests, InvariantTests, RandomSequenceTests, MembersOnEveryDisplayTests.
  - KokoPlatformTests: EngineEveryDisplayTests (10), EnginePointerTests, EngineObservingTests, EngineRuntimeStateTests, EngineRandomSequenceTests, EngineMenuTests.
- Fail-before-fix at f46ec49, in a throwaway worktree that has since been removed: FocusedDisplayTests exit 1 (:228, both rows) and EngineEveryDisplayTests exit 1 (:665, :675). Only the new rows failed.
- Scope: since the first review, the fixes touched only Sources/KokoCore/, Tests/KokoCoreTests/, Tests/KokoPlatformTests/, docs/spec/ and the workflow's own review.md. All of these are in the Issue's Files list. The worktree was clean before this file.
- Not verified: the real-Mac event order. The Issue's manual check after install is still open.

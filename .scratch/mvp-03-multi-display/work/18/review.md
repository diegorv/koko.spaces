VERDICT: APPROVED

Review of `git diff main...HEAD` (3ec92b4..3321e55) on branch issue/18-cmd-tab-to-a-parked-window-with-the-other-display-focused.

## Acceptance criteria

- [met] Test first (SW-20): a test that fails before the fix reproduces the steps above, with the events and the window ids the platform sends, and after the fix shows workspace 1 on the AW, TextEdit restored on the AW and focused. — `EngineEveryDisplayTests` "⌘Tab to a parked window shows its workspace on the focused display whatever app was in front" (Tests/KokoPlatformTests/EngineEveryDisplayTests.swift:169-252) runs the Engine loop on fixture A and sends step 3 as `LiveObservationTriggers.handle` does: `requestScan(thenActivate: TextEdit)`, then Finder's `.activated(Finder, nil)` and `requestScan(thenActivate: Finder)` (nil is what `AccessibilityWatcher.received` makes of Finder's window id 0). The "Finder clicked on the AW2724HF" row checks `desk.shown[AW] == 1`, the MacBook untouched, window 11 restored inside the AW's frame, TextEdit's last call `.focus` and `state.focusedWindow == TextEdit`. I reverted only line 40 of `Engine+Observing.swift` to `pid` and re-ran the file: both Finder rows failed (8 expectations, among them `desk.shown[target] == 1` and `focusedWindow == textEditKey`), the koko row passed; with the fix back all 3 cases pass. The fixture uses Workspace 3 for the Issue's empty Workspace 4 and leaves Herdr out, which changes nothing in the path under test.
- [met] With the MacBook focused, the same steps still show workspace 1 on the MacBook (existing tests keep passing). — The new test's "koko" and "Finder with no focused window" rows expect and get Workspace 1 on the MacBook with the AW2724HF left on Workspace 2. `FocusedDisplaySwitchTests` 11/11, `ActivatedTests` 11/11, `EngineObservingTests` 9/9 pass on the branch.
- [met] docs/spec/switching-and-show-all.md states the rule and its evidence. If the cause is a platform event order, the spec says so. — docs/spec/switching-and-show-all.md:143 states the rule (the post-scan activation reads the app frontmost when the scan ends with its focused window, whichever app asked last) and the platform order (TextEdit posts only "app activated", Finder posts a focus change with no window 10 to 50 ms later); :145 gives the evidence (Engine+Observing.swift:25-43, LiveWindowSystem.swift:55-61, the new Engine test). The line references match the code on the branch. See finding 2 for where the paragraph sits.
- [not met] Manual check after install (agent or owner, arrangement A; recorded in Comments): the three steps above show workspace 1 on the AW with TextEdit in front and not parked. `scripts/smoke.sh displays` and `prompts` still pass. — Not run: the Issue's `## Comments` section is empty. It needs this build installed, which is after the review; deliver or the owner records it.
- [met] The typecheck check and the full suite pass. — I ran `swift build --build-tests` (exit 0, 0 warnings) and `scripts/lint.sh` (exit 0). The targeted test files pass (list below). The full suite is deliver's to run.

## Findings

1. minor — Sources/KokoPlatform/Engine/Engine+Observing.swift:40 — The post-scan activation now names the frontmost app even when that app never asked for the scan, so a focus change from any app can now act on another app's window. When the app still reported as frontmost has its focused window parked in a hidden workspace, a trigger from a different app now switches the focused display to that workspace. Before the fix it paired the asker's pid with that window, matched nothing and only cleared the focus. I checked this with a throwaway Engine test, which I removed afterwards. It used fixture A, the MacBook switched to the empty Workspace 3 (TextEdit's window 11 parked), the fake still reporting window 11 as frontmost, and Finder sending `.activated(Finder, 21)` plus `requestScan(thenActivate: Finder)`. On the branch the AW2724HF switches from Workspace 2 to Workspace 1. With line 40 reverted the desk stays (3, 2). On the real Mac this needs a scan to end before `frontmostApplication` catches up with a koko switch. One way that could happen: the focus plan raises the next app's window and only then activates it (`AccessibilityPlan.focus`, `.raise` then `.activateApp`), so that app may post a main-window change while the old app is still frontmost. I did not check whether that happens; it is a timing race, visible and recoverable. Fix (optional, ask the owner first per the rare-race rule): keep the pids that asked since the last scan (a set instead of the one `activationAfterScan`). Use `frontmostPID` only when it is one of them, else the last asker with the observation's window as before. That still fixes Issue 18 (TextEdit asked) and never acts for an app that sent no trigger. Otherwise, record the wider window under "Known limitations" next to "⌘-Tab followed by a switch within one scan".
2. nit — docs/spec/switching-and-show-all.md:143-147 — The new paragraph and its own `Evidence:` line sit between the behavior's paragraph (:141) and that paragraph's `Evidence:` line (:147). The original evidence (`WorkspaceState+Activated.swift:39-48`, `ActivatedTests`, `FocusedDisplaySwitchTests`, `MembersOnEveryDisplayTests`) now follows the new paragraph's evidence, and the two Evidence lines run back to back. Fix: move the new paragraph and its Evidence line below :147.
3. nit — docs/spec/switching-and-show-all.md:145 — "the hand check after install is recorded in Issue 18's Comments" describes a record that does not exist yet (the Issue's Comments are empty). Fix: once deliver or the owner has run the check, keep the sentence; if it is not run, say the hand check is open, as :241 does for the owner's check.
4. nit — Sources/KokoPlatform/WindowSystem/LiveWindowSystem.swift:132 — The "rewrap" commit left one doc-comment line about 120 characters long ("never queues behind a hung one on the app's thread. It runs after the scan, outside its deadline: an app that") while the lines around it wrap near 80. Lint passes. Fix: rewrap the paragraph evenly.

Not findings:
- The line-reference updates in displays, eligibility-and-first-launch, parking-and-rescue, permissions-and-setup, send-and-hotkeys and windows-come-and-go follow from the longer `requestScan` doc comment and the moved lines in `LiveWindowSystem`. I checked them against the branch (Engine+Observing.swift:25-43 is `requestScan`, :61-64 and :84-97 the helpers and window-id check, LiveWindowSystem.swift:89-91 `activateKoko`, :60 `runningPIDs`). They are not scope creep.
- `activate` treats every nil window the same (it only clears the focused window), so falling back to `?? pid` with no frontmost app, and reporting koko's own pid with no window when koko is in front, behave as before.
- Issue 09's rule is unchanged: `WorkspaceState+Activated.swift` is not in the diff, and the target display stays `focusedDisplay ?? main`.

## Checks run

- Typecheck: `swift build --build-tests` exit 0, 0 `warning:` lines; `scripts/lint.sh` exit 0.
- Test verdict rests on these files, each run with `scripts/test-file.sh`, exit status read directly:
  - Tests/KokoPlatformTests/EngineEveryDisplayTests.swift: 6 tests, the new one with 3 cases, pass.
  - Tests/KokoPlatformTests/EngineObservingTests.swift: 9 pass.
  - Tests/KokoPlatformTests/DebugProbesTests.swift: 10 pass.
  - Tests/KokoPlatformTests/EngineDispatchTests.swift: 23 pass.
  - Tests/KokoPlatformTests/EngineRandomSequenceTests.swift: 3 pass (uses `FakeWindowSystem`'s derived `frontmostPID`).
  - Tests/KokoCoreTests/RandomSequenceTests.swift: 4 pass.
  - Tests/KokoCoreTests/ObservedTests.swift: 37 pass.
  - Tests/KokoCoreTests/ActivatedTests.swift: 11 pass.
  - Tests/KokoCoreTests/FocusedDisplaySwitchTests.swift: 11 pass.
- Probes, each reverted with `git checkout --` (worktree clean afterwards):
  - Line 40 reverted to `pid`: the new test fails in both Finder rows, so it reproduces the Issue's symptom.
  - The stale-frontmost probe in finding 1.
- Not run: the full suite (deliver's), the manual check after install, `scripts/smoke.sh displays` and `prompts`. `LiveWindowSystem`'s single read of `frontmostApplication` has no unit test (it runs only on the real Mac).

## Resolution

1. Accepted the second option: no owner could be asked in this run, so the code stays as reviewed and docs/spec/switching-and-show-all.md "Not covered" records the wider window as a known limitation, next to "⌘-Tab followed by a switch within one scan" (whose stale `:25-42` reference is now `:25-43`). The pid-set fix is left for the owner to decide.
2. Fixed: the new paragraph and its Evidence line now follow the behavior's own Evidence line.
3. Fixed: the Evidence line says the hand check after install is still open; the Issue's Comments do not record one.
4. Fixed: the doc comment paragraph in LiveWindowSystem.swift is rewrapped near 80 characters; no line references below it exist in docs.

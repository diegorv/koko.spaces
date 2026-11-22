VERDICT: APPROVED

## Previous findings

| # | Severity | Status | Evidence |
|---|---|---|---|
| 1 | minor | resolved | `WorkspaceState+Switch.swift:75` sets `focusedDisplay = main.id` in `newWorkspace`, after the guard, so a refused ⌃⌥⌘N (prompt open, nine workspaces) leaves the focus alone. The new `FocusedDisplayTests` row "new workspace" starts with a mouse-down on the AW2724HF (`#expect(state.focusedDisplay != expected)`) and expects the MacBook afterwards, so it is red without the line. The doc comment and `docs/spec/switching-and-show-all.md:34` state the rule. 8 cases pass. |
| 2 | minor (optional) | rejection stands | Registry to event is covered by `EngineHotkeyTests` "a pressed hotkey becomes its event in the stream", and event to display by `EngineEveryDisplayTests`. Both files pass. Running the press through the registry would add setup and test nothing new. |
| 3 | minor | resolved | `FocusedDisplaySwitchTests.swift:197-210` activates Notes' window 21 first and expects `.focus(21)` on the AW2724HF over the lowest key, 13. The MacBook side still expects 11. Passes. |
| 4 | nit | resolved | Both doc comments (`WorkspaceState+Switch.swift:61-69`, `AppDelegate.swift:22-25`) now wrap near 80 columns. |
| 5 | nit | rejection stands | No change, as round 1 proposed. An empty uuid names no connected display, so it acts as none. |

## Acceptance criteria re-checked

- [met] Test first: ⌃⌥⌘ + digit N for the workspace shown on the other display yields only a focus of that display's front member, or `.activateKoko` when it shows no window, and moves `focusedDisplay` there. With view `.showingAll`, the same collision ends show all with the re-assert of every display, then the focus on that display. — `FocusedDisplaySwitchTests.swift:190-214` now tells the lastFocused member (21) apart from the lowest key (13). The show-all and `.activateKoko` tests are unchanged and pass (FocusedDisplaySwitchTests, OtherDisplayWorkspaceTests exit 0).
- [met] A random-sequence guard counter for "a switch left the other display untouched", counting switches by `desk.shown` changing, fails if no run ever exercises it. — The `#expect(... > 0)` on the counter is unchanged. `switchLeftTheOtherDisplaysAlone` now also skips `before.isDeskReassertPending` (`RandomSequenceTests.swift:379`). That flag is set only after a display change made while the left button is down (`WorkspaceState+Observed.swift:224`). While it is set, every re-assert is meant to put back windows macOS moved, and invariant 6 already skips the same state (`WorkspaceState+Invariants.swift:65`). The exclusion is narrow and consistent with the product rule, not a weakened test. RandomSequenceTests exits 0, so the counter is still above 0 for every seed.
- [met] docs/spec/switching-and-show-all.md, docs/spec/send-and-hotkeys.md, docs/spec/bar-bridge.md, docs/spec/displays.md and docs/spec/zone-resize.md state the focused-display rule, the collision rule, the ⌘Tab rule, the URL's `display=`, the drift limitation, `pointer.swift`'s precondition, and each behaviour's multi-display status. — switching-and-show-all.md:34 adds the ⌃⌥⌘N rule (main display becomes focused until Issue 14). It matches the code. The rest is unchanged from round 1.
- [not met] Manual check after install (owner, MacBook plus AW2724HF; recorded in Comments): in arrangements A and B, typing in a window on the AW and pressing ⌃⌥⌘2 switches only the AW, and ⌃⌥⌘ plus the MacBook's workspace number moves the keyboard to the MacBook and moves no window. In A, ⌘Tab to a parked window of a hidden workspace shows it on the focused display. `scripts/smoke.sh displays` and `parking` pass in arrangements A and B, and the existing smoke suite still passes (`kk.switch` without a display sends the main display's key). — The Comments still do not record it. This is the owner's check after install. `defaults read com.apple.WindowManager EnableStandardClickToShowDesktop` still reports that the key does not exist, so `pointer check`, and with it `smoke.sh displays`, will refuse until that setting is "Only in Stage Manager". No smoke check ran, because it needs this build installed.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exits 0 with 0 warnings, and `scripts/lint.sh` exits 0. The targeted test files listed below all exit 0. The full suite is deliver's to run.

## Findings

No new findings. The fixes touch only the files the findings named, plus the guard in the random-sequence test and one spec sentence. No test was deleted or loosened, apart from the guard exclusion judged above.

## Checks run by this review

- Typecheck: `swift build --build-tests` exit 0, 0 warnings. `scripts/lint.sh` exit 0.
- Core test files through `scripts/test-file.sh`, each exit 0: FocusedDisplaySwitch, FocusedDisplay, RandomSequence, NewWorkspace, BuildMode, Switch, Delete, ShowAll, NamePromptModel, Invariant, OtherDisplayWorkspace, MainDisplayReads, MembersOnEveryDisplay, DisplayChange, CrossingDisplays.
- Platform test files, each exit 0: EngineEveryDisplay, Engine, EngineMenu, EngineRandomSequence, EngineHotkey.

## Not verified

- I did not revert the fix to watch the "new workspace" row go red. It fails by inspection: the row starts with the focus on the AW2724HF, and without the new line nothing in `newWorkspace` moves it.
- The fix report says the seed-42, step-3104 switch was correct. I did not trace that step. I judged the exclusion from the code paths cited above.

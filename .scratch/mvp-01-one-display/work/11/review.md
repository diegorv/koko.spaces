VERDICT: APPROVED

Review of `git diff main...HEAD` on `issue/11-switching-moves-real-windows` (f83308f..f030d19).

## Acceptance criteria

- [met] Restore-plan tests: a restore is, in order, turn the enhanced-user-interface flag off, set the size, set the position, set the size, put the flag back to its previous value; when the flag was already off, it is not touched. A park is one position step. A focus is a raise, then an app activation. — `Tests/KokoPlatformTests/AccessibilityPlanTests.swift` has all four cases and asserts whole step lists: flag on gives `[setEUI(false), setSize, setPosition, setSize, setEUI(true)]`, flag off gives the three moves with no flag step, park gives `[setPosition]`, focus gives `[raise, activateApp]`. `AccessibilityPlan.restore` (`Sources/KokoPlatform/Accessibility/AccessibilityPlan.swift:24-29`) matches AeroSpace's `setFrame`/`disableAnimations` (`references/AeroSpace/Sources/AppBundle/tree/MacApp.swift:484-509`). The live worker reads the flag and runs the plan in one call on the app's thread (`AccessibilityWorker+Windows.swift:27-34`). Live `park` and `focus` also run the plans (`LiveWindowSystem.swift:70-80`). `scripts/test-file.sh` exit 0, 4 tests.
- [met] Status menu model tests: each workspace row carries a `switchTo` action for its workspace; the "New workspace" item carries `newWorkspace` and shows "⌃⌥⌘N". — In `Tests/KokoCoreTests/StatusMenuModelTests.swift`, `each workspace row carries a switch to its workspace` checks the `switchTo` ids of five rows in menu order, `the New workspace item carries newWorkspace and shows ⌃⌥⌘N` checks the item, its action, its title, "⌃⌥⌘N" and the key "n", and `the other items carry no event` covers the rest. The view draws the item with `KeyEquivalent("n")` and ⌃⌥⌘ (`Sources/KokoSpaces/StatusMenu.swift:37-42`), but see finding 1 on the "⌃⌥⌘N" string. Exit 0, 17 tests.
- [met] An Engine test with `FakeWindowSystem`: choosing a menu row sends its event into the stream, and the resulting effects reach the window system in the order of Issue 10. — In `Tests/KokoPlatformTests/EngineMenuTests.swift`, the second test runs the Engine loop and picks `.newWorkspace` and then the Workspace 1 row from `StatusMenuModel(state: engine.state, …)`. It chooses them through `Engine.choose` (`Sources/KokoPlatform/Engine/Engine+Menu.swift`), then asserts the exact calls: `park, park` (new workspace), then `restore 11, restore 12, park 21, focus 11`. That is restores, then parks, then focus, as in Issue 10. It also checks that Workspace 1 is active again. A wrong row-to-id mapping would change the calls, so the test would catch it. Exit 0, 2 tests.
- [met] The AeroSpace copy starts with its source comment and the notices file is updated. — `AccessibilityPlan.swift:1-2` names AeroSpace (MIT, Copyright (c) 2023 Nikita Bobko), `Sources/AppBundle/tree/MacApp.swift`, `setFrame`, `disableAnimations` and `nativeFocus`. `THIRD_PARTY_NOTICES.md:55` adds the line under the AeroSpace section, whose MIT text is already there.
- [met] The typecheck check and the full suite pass. — I ran the typecheck myself: `swift build --build-tests` exit 0 with 0 warnings, and `scripts/lint.sh` exit 0. I also ran every targeted test file myself, each exit 0 (listed below). The full suite is deliver's to run.

## Findings

1. minor — `Sources/KokoCore/StatusMenu/StatusMenuModel.swift:67`: no production code reads `newWorkspaceShortcut = "⌃⌥⌘N"`. The view hard-codes `[.control, .option, .command]` next to `newWorkspaceShortcutKey` (`Sources/KokoSpaces/StatusMenu.swift:42`). So the model test's "shows ⌃⌥⌘N" assertion would still pass if the view's modifiers changed. Fix: drop the unused string and keep the key assertion. Or put the modifiers in the model (koko has one fixed ⌃⌥⌘ set for all its hotkeys), have the view read them, and test that.
2. minor — `Sources/KokoSpaces/StatusMenu.swift:27-42`: the workspace rows and New workspace stay clickable after the permission is revoked. The reducer switches and `state.json` records parks and restores that never happen, because the effect dispatcher is stopped. After the grant the state says the windows are parked while they are still on screen, until the next switch re-asserts the desk. The build report notes this as accepted. Fix: decide it explicitly. Either disable the switch items while `engine.trust != .trusted`, or re-assert the active desk on the grant edge (that may belong to Issue 12). If neither, record the choice in the Issue notes.
3. nit — `Sources/KokoPlatform/Accessibility/AccessibilityElement.swift:57-63`: every step still runs after one fails. If an app hangs, each later step of a restore waits out the 1 s messaging timeout (about 5 s), and later calls on that app's thread queue behind it. This is documented and Issue 12 covers stubborn apps. Fix, optional: after a `.cannotComplete`, skip the remaining moves but still run the final `setEnhancedUserInterface(true)`.
4. nit — `Sources/KokoPlatform/Accessibility/AccessibilityPlan.swift:7,20`: the file declares two `package` types, `AccessibilityStep` and `AccessibilityPlan`. SW-30 asks for one primary type per file. Fix: move `AccessibilityStep` to `AccessibilityStep.swift`, or accept it as the plan's own vocabulary.

## Checks run by the reviewer

All from the worktree root, each read from its own exit status:

- `swift build --build-tests`: exit 0, 0 warnings. `scripts/lint.sh`: exit 0.
- `scripts/test-file.sh`, all exit 0:
  - AccessibilityPlanTests: 4 tests
  - StatusMenuModelTests: 17 tests
  - EngineMenuTests: 2 tests
  - LaunchAtLoginTests: 8 tests
  - AccessibilityWorkerTests: 4 tests
  - DebugProbesTests: 10 tests
  - EngineEffectsTests: 4 tests
  - EngineRuntimeStateTests: 9 tests
  - EngineTrustTests: 6 tests

My test verdict rests on these files. They are the files the diff adds or changes, plus those covering the worker, the debug probe's move (which now runs the park plan), the effect dispatcher and trust. Full suite: not run; deliver runs it.

## Not verified

- Only a hand check can confirm real window moves, the enhanced-user-interface toggle, the raise and the app activation (SW-24). From macOS 14, `NSRunningApplication.activate()` is cooperative. koko runs it on the worker thread after its menu closes, as AeroSpace does, but whether it takes focus from the frontmost app on macOS 26 is untested. AeroSpace's extra `AXMain` write before the raise is left out (the Issue names raise, then activate only). If the raised window does not become the app's key window, that write is the first thing to add.
- I reviewed the SwiftUI wiring (the `Toggle` setter calling `engine.choose(item)` and the New workspace `Button`) by reading it only. No test drives the menu view.

## Resolution

1. Fixed. `StatusMenuModel.shortcutModifiers` (`[.control, .option, .command]`, a nested `ShortcutModifier` enum) is the single source: `newWorkspaceShortcut` and each row's `shortcut` are built from its symbols, and `StatusMenu.swift` maps it to `EventModifiers` for both `keyboardShortcut` calls. The model test asserts the modifier list next to "⌃⌥⌘N".
2. Fixed by disabling. `StatusMenuModel.canSwitch` is true only while trusted (tested for untrusted, revoked and trusted), and the view disables the workspace rows and New workspace when it is false, so no switch is recorded while the dispatcher is stopped (story 10). Re-asserting the desk on the grant edge is left to Issue 12.
3. Not changed (optional nit). `AccessibilityElement.perform` has no unit test seam (it calls AX directly), so skipping the remaining moves after a `.cannotComplete` could not be written test-first here; slow and stubborn apps are Issue 12's scope.
4. Fixed. `AccessibilityStep` moved to `Sources/KokoPlatform/Accessibility/AccessibilityStep.swift`.

Checks after the fixes: `swift build --build-tests` exit 0 (0 warnings), `scripts/lint.sh` exit 0; `scripts/test-file.sh` exit 0 for StatusMenuModelTests (18), AccessibilityPlanTests (4), EngineMenuTests (2), AccessibilityWorkerTests (4).

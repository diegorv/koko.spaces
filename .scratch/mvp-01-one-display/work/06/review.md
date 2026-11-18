VERDICT: CHANGES_REQUESTED

## Acceptance criteria

- [not met] Debug window list model tests: one row per tracked window with app, title, CoreGraphics window id and workspace name, ordered by workspace number, then app. — `Tests/KokoCoreTests/DebugWindowListTests.swift` checks one row per window with all four fields, and it checks app-then-id order inside one workspace (`[41, 31, 32]`). It does not check the order by workspace number. I removed the workspace-number key from the sort in a scratch copy (`.sorted { ($0.1.app, $0.1.windowID) < ... }`) and all 4 tests still passed (finding 1). The implementation at `Sources/KokoCore/Debug/DebugWindowList.swift:50` is right on inspection; the test does not prove it.
- [met] Probe text tests: the exact HUD texts above for each outcome, including a failed hotkey registration with its status code and a refused window move. — `Tests/KokoPlatformTests/ProbeTextTests.swift` checks "⌃⌥⌘1 pressed", "Esc pressed", "⌃⌥⌘1 not registered (status -9878)", "Mouse: 3 downs, 12 drags, ⇧ seen" / "⇧ not seen", "Moved window 11 by 20 pt and back", "Move failed: AX error -25200" and -25204, "Mouse tap not created" and "No tracked window in front". 4 passed.
- [met] Probe tests with a fake hotkey service, a fake mouse tap, a fake window system and an injected clock: the hotkey probe registers ⌃⌥⌘1 and Esc and unregisters both after exactly 10 s; a fired hotkey produces its HUD text; the mouse probe stops after 10 s and reports its counts; the move probe makes exactly two position writes, out and back. — `Tests/KokoPlatformTests/DebugProbesTests.swift` uses `FakeHotkeyRegistry`, `FakeMouseTap`, `FakeWindowSystem` and `FakeScheduler`. Both hotkeys are still registered at 10 s − 1 ms and both are unregistered at 10 s. Presses show their texts, and a press after the end shows nothing. The tap is still listening at 10 s − 1 ms; at 10 s it is stopped and "Mouse: 2 downs, 2 drags, ⇧ seen" is shown. The move probe writes `positionWrites == [(60,60), (40,60)]`. 10 passed.
- [met] A test with a fake trust source: no probe starts while untrusted. — `no probe starts while untrusted` in `DebugProbesTests.swift` uses `FakeTrustSource(initial: false)`. After all three probes are started it finds no hotkey calls, no tap calls, no observation, no position write and no HUD text. The trusted tests prove the `isTrusted` guards are what stops them.
- [met] The mouse tap's event mask holds mouse event types only (no key-down, key-up or flags-changed type), checked by a test on the mask value. — `Tests/KokoPlatformTests/LiveMouseTapTests.swift` asserts that `LiveMouseTap.eventMask` equals exactly the bits for leftMouseDown, leftMouseDragged and leftMouseUp, and that keyDown, keyUp and flagsChanged are each absent. 2 passed.
- [met] The copied files start with source comments; the notices file is updated. — `CarbonHotkeyRegistry.swift:1-2` names Plonk `App/Sources/plonk/HotkeyManager.swift` and `LiveMouseTap.swift:1-2` names `App/Sources/plonk/EventTap.swift`; both files exist in the Plonk reference, with copyright "(c) 2026 ostapondo". `AccessibilityElement.swift:1` keeps its source comment. `THIRD_PARTY_NOTICES.md` lists the mouse tap and the hotkey wrapper, and its Accessibility wrapper line now includes the focused window and the position write.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 and `scripts/lint.sh` exit 0, run in this review. The targeted test files listed below all pass. The full suite is deliver's to run.

## Findings

1. **major** `Tests/KokoCoreTests/DebugWindowListTests.swift:12-40` (fixture `stateAcrossThreeWorkspaces`) — The test named "… by workspace number, then app" cannot fail if the workspace-number order breaks. The fixture adds workspaces in number order (1, 2, then the unnumbered one). The apps also sort the same way by bundle id ("com.apple.Terminal" < "com.apple.finder", since uppercase sorts first). So array order, app-only order and number-first order all give the same rows. Mutation evidence: with the sort changed to `($0.1.app, $0.1.windowID) < ($1.1.app, $1.1.windowID)` in a scratch copy, `DebugWindowListTests` passed 4/4. Fix: change the fixture so each order gives different rows. Append the unnumbered workspace before a numbered one in `state.workspaces`, and put an app that sorts first in a higher-numbered workspace. For example, move Finder's 21 to workspace 2 ("Code") and Terminal's 12 to the unnumbered "Scratch", appended before "Code". The expected rows are then Terminal 11 (Workspace 1), finder 21 (Code), Terminal 12 (Scratch). This also covers "unnumbered last".
2. **minor** `Sources/KokoPlatform/WindowSystem/LiveWindowSystem.swift:70-74` — Every live observation now reads the frontmost app's focused window. The read runs after `WindowScan.answers` and outside its deadline. If that app answered the scan but then stops answering, each observation waits up to the messaging timeout (1 s, `AccessibilityWorker.swift:16`) before it reaches the core. Only the move probe uses `frontmostWindow` today. Fix: race the read against the same deadline as the scan, or read the focused window only when the probe asks. Accepting it with a comment naming the up-to-1 s delay is also fine.
3. **nit** `Sources/KokoPlatform/Hotkeys/HotkeyRegistry.swift:5,14` — One file declares two protocols (`HotkeyRegistry`, `HotkeyRegistration`), but SW-30 asks for one primary type per file. Fix: move `HotkeyRegistration` to `Hotkeys/HotkeyRegistration.swift`.
4. **nit** `Sources/KokoPlatform/Debug/DebugProbes.swift:50,76` — The probes check trust only when they start. If trust is revoked while one runs, the hotkeys stay registered and the tap stays installed until the 10 s end. The Issue's "run only while trusted" is met for starting, and the end comes on its own. No change is needed for a debug probe; note it for the services in later Issues, which must stop on the trust edge.

## Checks run in this review

- Typecheck: `swift build --build-tests` exit 0 (incremental, so earlier warnings would not show again; the build report says 0 warnings), and `scripts/lint.sh` exit 0.
- `scripts/test-file.sh`, each read from its own exit status, all exit 0:
  - `Tests/KokoCoreTests/DebugWindowListTests.swift`: 4 passed
  - `Tests/KokoPlatformTests/ProbeTextTests.swift`: 4 passed
  - `Tests/KokoPlatformTests/DebugProbesTests.swift`: 10 passed
  - `Tests/KokoPlatformTests/LiveMouseTapTests.swift`: 2 passed
  - `Tests/KokoPlatformTests/EngineTests.swift`: 5 passed (uses the changed `FakeWindowSystem`)
  - `Tests/KokoPlatformTests/EngineTrustTests.swift`: 6 passed (uses the changed `FakeWindowSystem`)
  - `Tests/KokoPlatformTests/AccessibilityWorkerTests.swift`: 4 passed (the worker extension changed)
- Mutation probe: in a `git archive HEAD` copy in the scratchpad, the workspace-number sort key was removed and `DebugWindowListTests` still passed (finding 1).
- The test verdict rests on the seven test files above. The full suite was not run (deliver's job).
- Worktree clean; the commit subjects are conventional with no `(Issue NN)` suffix.

## Spec and scope

- The Debug submenu sits just above Quit, after the divider, in the `.quit` case of `StatusMenu.swift`. Its probe buttons are disabled while untrusted. This matches spec § Menu, hotkeys, HUD.
- The hotkey wrapper follows SW-8: Carbon `RegisterEventHotKey` on the application event target, a 'KOKO' signature check, `MainActor.assumeIsolated`, and the status code thrown and shown, never ignored. The key codes and Carbon modifier masks are correct: `kVK_ANSI_1` 0x12, `kVK_Escape` 0x35, cmd 0x100, shift 0x200, option 0x800, control 0x1000.
- The mouse tap matches Plonk's `EventTap`. It is listen-only, re-enables itself on `tapDisabledByTimeout`/`ByUserInput`, invalidates its port on stop and runs on the main actor. ⇧ is read from `CGEventSource.flagsState(.combinedSessionState)`, never from a keyboard tap.
- The position write runs on the app's worker (SW-4, SW-5), with the messaging timeout set on the window element (SW-6). It uses CG bounds, which are in the same top-left space as AX (SW-41).
- No scope creep. Filling `Observation.frontmostWindow` is needed by the move probe; the old comment on main named that probe as its first user. Nothing in `KokoCore` reads the field yet.
- Not verified: anything live (Carbon, the tap, the AX write, the focused-window read, the menu drawing). That is Issue 07's hand check (SW-24).

## Resolution

1. major, fixed in 66c9edf. The fixture now appends the unnumbered "Scratch" (Terminal 12) before workspace 2 "Code" (Finder 21), so array order, app-only order and number-first order give three different row lists. Mutation re-run in the worktree (reverted after): with the sort key `workspace.number ?? Int.max` replaced by a constant, `DebugWindowListTests` fails at DebugWindowListTests.swift:55 (1 of 4 tests).
2. minor, fixed in 32e8a96 by accepting the delay with a comment. `LiveWindowSystem.frontmostWindow(answers:)` now states that the read runs after the scan, outside its deadline, and can add up to the messaging timeout (1 s, SW-6) when the frontmost app stops answering right after the scan. A second deadline for one call was judged not worth its code for a bounded, recoverable delay.
3. nit, fixed in aca460b: `HotkeyRegistration` moved to Sources/KokoPlatform/Hotkeys/HotkeyRegistration.swift (SW-30).
4. nit, no change, as the finding says. The trust-edge stop is left to the services of later Issues.

Checks after the fixes: `swift build --build-tests` exit 0, `scripts/lint.sh` exit 0; `scripts/test-file.sh` exit 0 for DebugWindowListTests (4 passed), DebugProbesTests (10 passed), EngineTests (5 passed), EngineTrustTests (6 passed).

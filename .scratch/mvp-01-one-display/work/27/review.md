VERDICT: CHANGES_REQUESTED

## Acceptance criteria

- [met] A failing Engine test shows Esc registered while a rename prompt is open in build mode. — New test `Esc is not registered while a rename prompt is open in build mode and is registered once it closes` (Tests/KokoPlatformTests/EngineHotkeyTests.swift:183). I put main's HotkeyService.swift back and ran `scripts/test-file.sh Tests/KokoPlatformTests/EngineHotkeyTests.swift`: exit 1, the new test failed with "Time limit was exceeded: 60.000 seconds" (it waits for Esc to unregister after `openRename()`, which never happens), and the other 6 passed. Then I restored the file.
- [met] With the fix it passes, and Esc is registered again after the rename is confirmed or cancelled. — On the branch HEAD, EngineHotkeyTests ran 7/7, exit 0. The test checks that Esc comes back after `cancelRename()` and again after `confirmRename(to: "Code")`. It also checks that the workspace is renamed to "Code" and build mode stays on.
- [met] The existing hotkey and name-prompt tests pass unchanged. — The existing test bodies in EngineHotkeyTests and NamePromptModelTests are unchanged. EngineHotkeyTests passed 7/7 and NamePromptModelTests (Tests/KokoCoreTests) 4/4. The shared `waitUntil` helper did change: it now also stops on cancellation (see finding 3). That only matters once a time limit has already failed the test.
- [met] The typecheck check and the full suite pass. — `swift build --build-tests` exit 0 with 0 warnings, and `scripts/lint.sh` exit 0. The targeted tests pass: EngineHotkeyTests 7/7, NamePromptModelTests 4/4, EngineTests 6/6, EngineMenuTests 2/2. The full suite (`swift test`) is deliver's to run.

## Findings

1. **blocker**: Sources/KokoPlatform/Hotkeys/HotkeyService.swift:53 (with Sources/KokoPlatform/Engine/Engine+Rename.swift). If the workspace being renamed is deleted while its rename prompt is open, `renaming` keeps pointing at it. From then on the build-mode Esc is never registered again, until the user opens Rename… and cancels it.
   - **How it happens:** `NamePromptModel` returns nil for a `renaming` id that names no workspace, so the panel hides and nothing calls `cancelRename()`. But the new gate checks `renaming == nil`, not whether a prompt actually exists.
   - **Probe (temporary test, removed afterwards):** two workspaces, build mode on, `openRename()`, `send(.delete(active))`, `send(.setBuildMode(true))`. Result: `renaming=Optional(WorkspaceID(rawValue: 2)) view=building model=nil escRegistered=false`.
   - **Reachable from the UI:** "Delete workspace…" in the build-mode panel (BuildModePanelView.swift:47) and in the status menu both delete the active workspace, which is the one Rename… targets. The rename panel is non-activating, so both stay clickable while it is open.
   - **Why it is a regression:** on main the stale `RenameRequest` did no harm, since the hotkeys never read it. On this branch it silently disables the very key this Issue is about.
   - **Fix:** gate on the prompt as it is drawn, for example `NamePromptModel($0.state, renaming: $0.renaming) == nil` in place of the two separate checks. That covers both prompts and a stale id. Another option is to clear `renaming` in the Engine when its workspace no longer exists. Add an EngineHotkeyTests case: delete the workspace being renamed, enter build mode again, and expect Esc registered.
2. **nit**: Sources/KokoCore/NamePrompt/NamePromptModel.swift:4. The doc still says "the workspace the app is renaming", but the open rename now lives in the Engine (`Engine.renaming`), and `RenameRequest` is gone. Fix: say "the workspace the Engine is renaming (Rename…)".
3. **nit**: Tests/KokoPlatformTests/EngineHotkeyTests.swift:105. The shared `waitUntil` helper now also stops when the task is cancelled. Without this, a failing test spins forever after its time limit, so the change is justified, and it only matters after a test has already failed. It is recorded here because the criterion says the existing tests run "unchanged": their bodies are unchanged, their helper is not. No change needed.

## Checks run

- Typecheck: `swift build --build-tests` exit 0 with no warnings, and `scripts/lint.sh` exit 0.
- Test files my test verdict rests on, each run with `scripts/test-file.sh` and read from its own exit status:
  - Tests/KokoPlatformTests/EngineHotkeyTests.swift (7/7)
  - Tests/KokoCoreTests/NamePromptModelTests.swift (4/4)
  - Tests/KokoPlatformTests/EngineTests.swift (6/6)
  - Tests/KokoPlatformTests/EngineMenuTests.swift (2/2)
- Red check: the new test fails against main's HotkeyService.swift (time limit exceeded).
- Probes: a temporary test in EngineHotkeyTests for finding 1. It was reverted with `git checkout`, and the worktree is clean apart from this file.
- Scope: the new `Engine+Rename.swift`, the deleted `RenameRequest.swift` and the app rewiring all follow the Issue's Fix note. I found no scope creep.
- Rules: SW-37 holds (the controller's observation task still captures `[weak self, engine]` and is cancelled in `deinit`). SW-22 holds (the test uses the existing hand-written fakes).

Not verified: the real panel's Esc behaviour (the Issue's hand check, for the main session after delivery), and the full suite (deliver).

## Resolution

1. **Fixed** in 7997638. The build-mode gate in Sources/KokoPlatform/Hotkeys/HotkeyService.swift now reads `NamePromptModel($0.state, renaming: $0.renaming) == nil`, the prompt as it is drawn, in place of the separate `namePrompt` and `renaming` checks. A stale `renaming` id that names no workspace no longer keeps Esc off. New test in Tests/KokoPlatformTests/EngineHotkeyTests.swift: `Esc is registered in build mode again after the workspace being renamed is deleted` (new workspace, Rename…, delete it, enter build mode again, expect Esc registered). It failed before the fix (time limit exceeded) and passes after it.
2. **Fixed** in ea20f87. The NamePromptModel doc now says "the workspace the Engine is renaming (Rename…)".
3. No change needed, as the finding says.

Checks after the fixes: `swift build --build-tests` exit 0 with 0 warnings, `scripts/lint.sh` exit 0, EngineHotkeyTests 8/8, NamePromptModelTests 4/4.

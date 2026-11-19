# 27: Esc cancels Rename… in build mode

**What to build:** in build mode, with the Rename… prompt open, Esc cancels the rename, as it does outside build mode. Today the build-mode Esc stays a registered global hotkey while the rename prompt is open, because the hotkey service sees only the new-workspace prompt (core state) and not the rename prompt (app-only state). Esc is swallowed and leaves build mode; the prompt stays open, and only a second Esc reaches its Cancel.

**Files:** Sources/KokoSpaces/RenameRequest.swift, Sources/KokoSpaces/NamePromptController.swift, Sources/KokoSpaces/NamePromptView.swift, Sources/KokoSpaces/KokoSpacesApp.swift, Sources/KokoPlatform/Engine/Engine.swift, Sources/KokoPlatform/Hotkeys/HotkeyService.swift, Tests/KokoPlatformTests/EngineHotkeyTests.swift

**Blocked by:** none

**Status:** resolved

**Notes:**

- Found by the MVP 01b architecture analysis on 2026-11-18, by reading the code: HotkeyService.swift:51-52 registers the build-mode Esc while `desk.view == .building && namePrompt == nil`; the rename prompt lives in RenameRequest.swift (app state); NamePromptView.swift:5-9 says Esc closes a rename prompt. Not reproduced by hand yet.
- **Test first**, in EngineHotkeyTests with the fake hotkey registry: in build mode, open a rename prompt; expect Esc not registered; confirm or cancel the rename; expect Esc registered again. Run it and see it fail.
- **Fix**: make the rename prompt visible to the hotkey service. The smallest fit is to move "a rename prompt is open for workspace w" from the app into the Engine as observed, non-persisted state (it is not core state: nothing in the reducer depends on it), with methods to open, confirm and cancel it that take over the logic now split between the root's rename closure, RenameRequest, NamePromptController and NamePromptView. The hotkey service adds that condition. Keep the new-workspace prompt as it is.
- Hand check for the main session after delivery (not part of the build): build mode, Rename…, Esc closes the prompt and build mode stays on.

**Rules:** SW-15, SW-22, SW-37.

- [x] A failing Engine test shows Esc registered while a rename prompt is open in build mode.
- [x] With the fix it passes, and Esc is registered again after the rename is confirmed or cancelled.
- [x] The existing hotkey and name-prompt tests pass unchanged.
- [x] The typecheck check and the full suite pass.

## Comments

- 2026-11-18, branch `issue/27-esc-cancels-rename-in-build-mode`: the open rename prompt moved into the Engine as observed, non-persisted state (Engine+Rename.swift, RenameRequest.swift removed); HotkeyService registers the build-mode Esc only while no name or rename prompt is open. New EngineHotkeyTests cover Esc during and after a rename. Review round 1: CHANGES_REQUESTED (fixed); round 2: APPROVED. Full suite passed (139 + 284 tests, exit 0).

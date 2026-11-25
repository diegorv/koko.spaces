# Issue 27 discovery

Repeats the build-mode Esc gating of the new-workspace prompt (tested in
`EngineHotkeyTests`, last test); only the rename prompt's condition is new.

## Files
- `Sources/KokoPlatform/Hotkeys/HotkeyService.swift:51-53`: Esc gate reads
  `desk.view == .building && namePrompt == nil`; it cannot see the rename prompt.
- `Sources/KokoSpaces/RenameRequest.swift`: the app-only `@Observable` holding the
  workspace being renamed. Deleted: its state moves into the Engine.
- `Sources/KokoPlatform/Engine/Engine.swift:20-23`: gains an observed, non-persisted
  `package private(set) var renaming: WorkspaceID?` (stored properties cannot live in
  an extension).
- New `Sources/KokoPlatform/Engine/Engine+Rename.swift` (pattern of `Engine+Menu.swift`):
  `openRename()` (active workspace, nothing when none), `confirmRename(to:)` (sends
  `.rename(w, to:)`, closes), `cancelRename()` (closes).
- `Sources/KokoSpaces/KokoSpacesApp.swift:77-79`: the menu's rename closure calls
  `engine.openRename()`.
- `Sources/KokoSpaces/NamePromptController.swift`: drops `renameRequest` and
  `rename(_:)`; observes `NamePromptModel(engine.state, renaming: engine.renaming)`; a
  new-workspace prompt closes a pending rename with `engine.cancelRename()`.
- `Sources/KokoSpaces/NamePromptView.swift:12,17,47-58`: reads `engine.renaming`; the
  rename branch of confirm and cancel calls the Engine methods.
- `Tests/KokoPlatformTests/EngineHotkeyTests.swift`: one new test.

## Plan (test first)
1. Add `renaming` and the three Engine methods (no hotkey change), and the test: build
   mode, `openRename()` -> Esc unregistered; `cancelRename()` -> registered;
   `openRename()` -> unregistered; `confirmRename(to: "Code")` -> registered and the
   workspace is named "Code", build mode still on. Run it, see it fail (times out at
   the first wait, since Esc stays registered).
2. Add `&& $0.renaming == nil` to the hotkey gate; test passes.
3. Rewire the app (root closure, controller, view), delete `RenameRequest.swift`.
4. Targeted checks: typecheck, `EngineHotkeyTests`, `NamePromptModelTests`.

## Risks and defaults
- The failing test's first wait would hang without a guard: the test carries
  `.timeLimit(.minutes(1))` like its neighbours, so a failure is a timeout.
- Default: the "a new workspace's prompt replaces a pending rename" rule stays in the
  controller (now `engine.cancelRename()`), as the Issue says to keep the new-workspace
  prompt as it is; the Esc gate is off while either prompt is open anyway.
- Nothing persisted changes: `renaming` is not in `WorkspaceState`.

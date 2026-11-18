# Issue 17 discovery

Builds on work/10 (`newWorkspace`, `assertDesk`) and work/16 (`rename`, build-mode panel, Esc watcher in `HotkeyService`). New files unless a line is given.

## Files
- Core:
  - `Workspace/WorkspaceState.swift:17-24`: transient `namePrompt: WorkspaceID?` (the workspace the open name prompt names), like `drag`; not in the runtime state's `CodingKeys`.
  - `Events/Event.swift:18-27` + `Workspace/WorkspaceState+Handle.swift:22-31`: `cancelNewWorkspace`.
  - `Workspace/WorkspaceState+Switch.swift:13-40`: `newWorkspace` opens the prompt; `switchTo` closes it; `cancelNewWorkspace` next to them (reuses the private `focusEffect`).
  - `Workspace/WorkspaceState+BuildMode.swift:9-18, 72-77`: leaving build mode closes it; `rename` of that workspace closes it.
  - `Workspace/WorkspaceState+Relaunch.swift:28-31`: a relaunch starts with no prompt.
  - `NamePrompt/NamePromptModel.swift`: `init?(state)`: workspace id + pre-filled `text` (its name).
  - `BuildMode/BuildModePanelModel.swift:18`: nil while the prompt is open ("build mode then shows its panel").
- Platform: `Hotkeys/HotkeyService.swift:50`: build-mode bindings only while building and `namePrompt == nil`.
- App: `NamePromptController.swift` (NSPanel subclass, non-activating, `canBecomeKey`, `makeKeyAndOrderFront`, shown while the model exists) + `NamePromptView.swift` (TextField focused on appear, Return -> `rename`, Cancel button with `.cancelAction` (Esc) -> `cancelNewWorkspace`); `KokoSpacesApp.swift:56-65` builds it. The menu already sends `newWorkspace`, so it uses the flow as is.
- Tests: `NewWorkspaceTests` (+rename/cancel/joined window), `NamePromptModelTests` (new), `BuildModePanelModelTests` (+1), `EngineHotkeyTests` (+1), `RandomEvents` / `RandomSequenceTests` (cancels counted).

## Plan (test first, one commit per step)
1. `namePrompt` + `cancelNewWorkspace` rules -> `NewWorkspaceTests`.
2. `NamePromptModel`, panel model waits for the prompt -> `NamePromptModelTests`, `BuildModePanelModelTests`.
3. Esc off while the prompt is open -> `EngineHotkeyTests`.
4. Random generator -> `RandomSequenceTests`.
5. Prompt panel + composition root -> typecheck.

## Prior art
`NewWorkspaceTests.launched`, `SwitchTests` (effects compared with a switch), `BuildModePanelModelTests.building`, `EngineHotkeyTests` Esc tests (`waitUntil`).

## Defaults taken
- The prompt's open state is transient (not persisted): after a crash koko relaunches in build mode with the workspace kept and no prompt.
- `rename` of the prompted workspace closes the prompt even when the name is blank: Return on an empty field keeps "Workspace n".
- A switch (any, including to the active workspace) and leaving build mode (⌃⌥⌘M, Done) close the prompt and keep the new workspace.
- `cancelNewWorkspace` with no prompt open, or with no `previous`, changes nothing. After it, `previous` is nil (the one before is not remembered). Joined windows become members of `previous` with a free placement at their frame (shown frame, or last shown when parked), like `sendFrontWindow`; the effects are `assertDesk` + focus, as `switchTo`.
- While the prompt is open the build-mode panel is hidden; the zones still show (passive overlay).
- No new invariant: the spec lists eight.

## Risks
- Key focus, text selection and Esc in the real panel are checked by hand (SW-24). The Engine test waits on the Esc watcher with `Task.yield`.
- The random generator draws cancel and confirm from the hotkey stream while the prompt is open; counters may shift per seed.

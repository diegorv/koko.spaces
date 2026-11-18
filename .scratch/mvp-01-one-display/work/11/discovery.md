# Issue 11 discovery

Builds on Issue 06 (work/06: position write on the worker) and Issue 10 (work/10: effects, `EffectDispatcher`, `FakeWindowSystem.calls`). New files unless a line is given.

## Files
- Platform:
  - `Accessibility/AccessibilityPlan.swift`: `AccessibilityStep` (set the enhanced-user-interface flag, set size, set position, raise, activate the app) and the pure plans `restore(to:isEnhancedUserInterfaceOn:)`, `park(at:)`, `focus`. The restore order and the flag toggle are AeroSpace's (`Sources/AppBundle/tree/MacApp.swift`, `setFrame` and `disableAnimations`), copied with a source comment.
  - `Accessibility/AccessibilityElement.swift:42-56`: the window lookup by CG id is shared; new `enhancedUserInterface(ofApp:)` read and `perform(_:onWindow:inApp:pid:)`, which carries out each step.
  - `Accessibility/AccessibilityWorker+Windows.swift`: `restore`, `park`, `focus` on the app's thread (read the flag, build the plan, perform it).
  - `WindowSystem/LiveWindowSystem.swift:72-81`: the three stubs call the worker.
  - `Engine/Engine+Menu.swift`: `choose(_ item:)` sends the item's event, if it has one.
- Core: `StatusMenu/StatusMenuModel.swift:30-97`: `Item.newWorkspace` after the workspace rows; `Item.action` (`switchTo(id)` for a row, `newWorkspace` for the new item, nil otherwise); `newWorkspaceTitle`, `newWorkspaceShortcut = "⌃⌥⌘N"`, `newWorkspaceShortcutKey`.
- App: `KokoSpaces/StatusMenu.swift:27-34`: rows switch on click; a "New workspace" button with ⌃⌥⌘N. `KokoSpacesApp.swift:30` stale comment about effect dispatch.
- Tests: platform `AccessibilityPlanTests` (new), `EngineMenuTests` (new, `FakeWindowSystem`); core `StatusMenuModelTests` (item lists gain `.newWorkspace`).
- `THIRD_PARTY_NOTICES.md`: AeroSpace frame-setting order and the animation toggle.

## Plan (test first, one commit per step)
1. Plans + `AccessibilityPlanTests` -> verify: test file passes.
2. Execute plans on the worker, live window system, notices -> verify: typecheck (AX is verified by hand, SW-24).
3. Menu model actions and New workspace item -> `StatusMenuModelTests`.
4. `Engine.choose` -> `EngineMenuTests`: choosing a model row sends its event; calls match Issue 10's order.
5. Menu view -> typecheck.

## Prior art
`EngineEffectsTests` (`launchedEngine`, `notesOpened`, `finish` + `run`), `StatusMenuModelTests` (`row(...)`).

## Defaults taken
- Every step of a plan runs even after one fails; the first failure is thrown after the last step, so the flag is always put back (AeroSpace ignores failed sets).
- A flag that cannot be read (no such attribute) counts as off and is not touched; a read that times out fails the restore.
- The app is activated through `NSRunningApplication.activate()` on the worker thread, as AeroSpace does; AeroSpace's extra "set main" step is left out (the Issue names raise, then activate).
- The menu draws a divider, then "New workspace", after the workspace rows; rows and the item are enabled whatever the trust (a click while not trusted changes the state but moves nothing, as Issue 10's dispatcher already does).

## Risks
- Real moves, focus and the flag are checked by hand (SW-24); `activate()` is cooperative on macOS 14+ and may not take focus from the frontmost app.
- A hung app makes each step of its plan wait out the messaging timeout (up to 5 s for a restore); Issue 12 handles stubborn apps.

## Found while building
- The worker's `pid` became module-internal so the activation step can find the app; live `park` and the debug probe's `setPosition` share the worker's position write, which runs the park plan.
- "New workspace" shows also before the first launch (an empty state); the core ignores the event then, as Issue 10 decided. `LaunchAtLoginTests` asserts the items after the workspace rows, so its expectation gained `.newWorkspace`.
- The Engine menu test runs `engine.run()` in a task, so the menu is drawn from handled state before a row is chosen.
